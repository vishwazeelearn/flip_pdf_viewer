import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'pdf_page_cache.dart';
import 'widgets/thumbnail_drawer.dart';

/// Specifies how pages are presented in the flip viewer.
enum SpreadMode {
  /// Automatically picks [dual] on wide screens/landscape and [single] in portrait.
  auto,

  /// Always presents a single page that flips like a tablet / sheet.
  single,

  /// Presents a two-page spread with a center spine, flipping left and right pages.
  dual,
}

/// Controller for programmatic navigation and state inspection of [FlipPdfViewer].
class FlipPdfController extends ChangeNotifier {
  FlipPdfController({
    int initialPage = 1,
    SpreadMode initialSpreadMode = SpreadMode.auto,
  })  : _currentPage = initialPage < 1 ? 1 : initialPage,
        _spreadMode = initialSpreadMode;

  int _currentPage = 1;
  int _pageCount = 0;
  bool _isLoading = true;
  bool _isReady = false;
  Object? _error;
  SpreadMode _spreadMode = SpreadMode.auto;
  double _zoomLevel = 1.0;
  double _minZoom = 1.0;
  double _maxZoom = 4.0;
  bool _enableTextSelection = true;
  PdfPageCache? _pageCache;
  void Function(double newZoom)? _zoomChangeHandler;

  // Attached page flip handler callback
  Future<void> Function(int targetPage, {bool animated})? _pageNavigationHandler;

  /// Attached rasterized page cache (if document is loaded).
  PdfPageCache? get pageCache => _pageCache;

  /// Current 1-based page number.
  int get currentPage => _currentPage;


  /// Total number of pages in the loaded document.
  int get pageCount => _pageCount;

  /// Whether the document is currently loading.
  bool get isLoading => _isLoading;

  /// Whether the document is fully loaded and ready to be viewed.
  bool get isReady => _isReady;

  /// Any error that occurred while loading or rendering the document.
  Object? get error => _error;

  /// The active [SpreadMode] (auto, single, or dual).
  SpreadMode get spreadMode => _spreadMode;

  /// Current zoom multiplier (default 1.0).
  double get zoomLevel => _zoomLevel;

  /// Minimum permitted zoom level.
  double get minZoom => _minZoom;

  /// Maximum permitted zoom level.
  double get maxZoom => _maxZoom;

  /// Whether the viewer is currently zoomed in (> 1.05x).
  bool get isZoomed => _zoomLevel > 1.05;

  /// Whether text selection is enabled.
  bool get enableTextSelection => _enableTextSelection;

  /// Whether there is a previous page to flip back to.
  bool get canGoToPreviousPage => _currentPage > 1;

  /// Whether there is a next page to flip forward to.
  bool get canGoToNextPage => _currentPage < _pageCount;

  bool _isDualPageActive = false;

  /// Whether dual page presentation is currently active (either forced dual or auto on landscape/wide screen).
  bool get isDualPageSpread =>
      _spreadMode == SpreadMode.dual ||
      (_spreadMode == SpreadMode.auto && _isDualPageActive);

  /// Navigates to a specific [pageNumber] (1-based index).
  ///
  /// If [animated] is true, smoothly animates the 3D page flip.
  Future<void> goToPage(int pageNumber, {bool animated = true}) async {
    final clamped = pageNumber.clamp(1, _pageCount > 0 ? _pageCount : 1);
    if (clamped == _currentPage && _isReady) return;

    if (_pageNavigationHandler != null) {
      await _pageNavigationHandler!(clamped, animated: animated);
    } else {
      _currentPage = clamped;
      notifyListeners();
    }
  }

  /// Flips to the next page.
  Future<void> nextPage({bool animated = true}) async {
    if (canGoToNextPage) {
      final step = isDualPageSpread ? 2 : 1;
      await goToPage(_currentPage + step, animated: animated);
    }
  }

  /// Flips to the previous page.
  Future<void> previousPage({bool animated = true}) async {
    if (canGoToPreviousPage) {
      final step = isDualPageSpread ? 2 : 1;
      await goToPage(_currentPage - step, animated: animated);
    }
  }

  /// Jumps to the first page (page 1).
  Future<void> firstPage({bool animated = true}) async {
    await goToPage(1, animated: animated);
  }

  /// Jumps to the last page.
  Future<void> lastPage({bool animated = true}) async {
    if (_pageCount > 0) {
      await goToPage(_pageCount, animated: animated);
    }
  }

  /// Changes the [SpreadMode] (single, dual, or auto).
  void setSpreadMode(SpreadMode mode) {
    if (_spreadMode != mode) {
      _spreadMode = mode;
      notifyListeners();
    }
  }

  /// Toggles text selection on and off.
  void setTextSelectionEnabled(bool enabled) {
    if (_enableTextSelection != enabled) {
      _enableTextSelection = enabled;
      notifyListeners();
    }
  }

  /// Updates the zoom level.
  void setZoomLevel(double zoom, {bool notifyHandler = true}) {
    final clamped = zoom.clamp(_minZoom, _maxZoom);
    if ((_zoomLevel - clamped).abs() > 0.001) {
      _zoomLevel = clamped;
      if (notifyHandler) {
        _zoomChangeHandler?.call(clamped);
      }
      notifyListeners();
    }
  }

  /// Updates zoom level from user gestures (e.g. pinch-to-zoom) without triggering the programmatic zoom handler.
  void updateZoomFromGesture(double zoom) {
    final clamped = zoom.clamp(_minZoom, _maxZoom);
    if ((_zoomLevel - clamped).abs() > 0.001) {
      _zoomLevel = clamped;
      notifyListeners();
    }
  }

  /// Zooms in by [step] (default +0.5x).
  void zoomIn({double step = 0.5}) {
    setZoomLevel(_zoomLevel + step);
  }

  /// Zooms out by [step] (default -0.5x).
  void zoomOut({double step = 0.5}) {
    setZoomLevel(_zoomLevel - step);
  }

  /// Resets zoom back to default 1.0.
  void resetZoom() {
    setZoomLevel(1.0);
  }

  /// Opens the thumbnail grid picker modal sheet if document is loaded.
  void showThumbnails(BuildContext context, {Color accentColor = Colors.blueAccent}) {
    if (_pageCache != null) {
      FlipPdfThumbnailPicker.show(
        context,
        controller: this,
        pageCache: _pageCache!,
        accentColor: accentColor,
      );
    }
  }

  @internal
  void attachPageCache(PdfPageCache cache) {
    _pageCache = cache;
    notifyListeners();
  }

  @internal
  void detachPageCache() {
    _pageCache = null;
  }

  @internal
  void attachZoomHandler(void Function(double newZoom) handler) {
    _zoomChangeHandler = handler;
  }


  @internal
  void detachZoomHandler() {
    _zoomChangeHandler = null;
  }

  // --- Internal methods used by FlipPdfViewer ---

  @internal
  void attachNavigationHandler(
    Future<void> Function(int targetPage, {bool animated}) handler,
  ) {
    _pageNavigationHandler = handler;
  }

  @internal
  void detachNavigationHandler() {
    _pageNavigationHandler = null;
  }

  @internal
  void setIsDualPageActive(bool isDual) {
    if (_isDualPageActive != isDual) {
      _isDualPageActive = isDual;
    }
  }

  @internal
  void updateDocumentReady({required int pageCount}) {
    _pageCount = pageCount;
    _currentPage = _currentPage.clamp(1, pageCount > 0 ? pageCount : 1);
    _isLoading = false;
    _isReady = true;
    _error = null;
    notifyListeners();
  }

  @internal
  void updateLoadingState(bool loading) {
    if (_isLoading != loading) {
      _isLoading = loading;
      notifyListeners();
    }
  }

  @internal
  void updateError(Object error) {
    _error = error;
    _isLoading = false;
    _isReady = false;
    notifyListeners();
  }

  @internal
  void updateCurrentPage(int page) {
    if (_currentPage != page) {
      _currentPage = page.clamp(1, _pageCount > 0 ? _pageCount : 1);
      notifyListeners();
    }
  }
}
