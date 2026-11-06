import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'flip_pdf_controller.dart';
import 'page_flip_widget.dart';
import 'pdf_page_cache.dart';
import 'pdf_source.dart';
import 'widgets/pdf_controls_overlay.dart';

/// Callback type for custom loading builder.
typedef FlipPdfLoadingBuilder = Widget Function(BuildContext context);

/// Callback type for custom error builder.
typedef FlipPdfErrorBuilder = Widget Function(BuildContext context, Object error);

/// Callback type for custom page overlay builder (e.g. annotations, page numbers).
typedef FlipPdfPageOverlayBuilder = Widget Function(
  BuildContext context,
  int pageNumber,
  Size pageSize,
);

/// A Flutter widget that displays PDF documents with an interactive 3D page flip effect.
///
/// Supports loading from:
/// - Remote URLs: [FlipPdfViewer.network]
/// - Raw bytes ([Uint8List]): [FlipPdfViewer.data]
/// - Asset bundle: [FlipPdfViewer.asset]
/// - Local file: [FlipPdfViewer.file]
class FlipPdfViewer extends StatefulWidget {
  /// Creates a [FlipPdfViewer] using a custom [PdfSource].
  const FlipPdfViewer({
    super.key,
    required this.source,
    this.controller,
    this.title,
    this.showControls = true,
    this.autoHideControls = true,
    this.controlsAutoHideDuration = const Duration(seconds: 4),
    this.spreadMode = SpreadMode.auto,
    this.animationDuration = const Duration(milliseconds: 450),
    this.animationCurve = Curves.easeInOutCubic,
    this.showSpineShadow = true,
    this.showPageShadow = true,
    this.backgroundColor = const Color(0xFF181818),
    this.pageBackgroundColor = Colors.white,
    this.accentColor = Colors.blueAccent,
    this.enableTapToFlip = true,
    this.enableSwipeToFlip = true,
    this.enableKeyboardNavigation = true,
    this.enableZoom = true,
    this.minZoom = 1.0,
    this.maxZoom = 4.0,
    this.enableTextSelection = true,
    this.textSelectionColor = const Color(0x662196F3),
    this.onTextSelected,
    this.maxCachedPages = 10,
    this.devicePixelRatio,
    this.onPageChanged,
    this.onDocumentLoaded,
    this.onError,
    this.loadingBuilder,
    this.errorBuilder,
    this.contentPadding,
    this.pageOverlayBuilder,
    this.passwordProvider,
  });

  /// Creates a [FlipPdfViewer] that downloads and renders a PDF from a remote HTTP/HTTPS [url].
  FlipPdfViewer.network(
    String url, {
    Key? key,
    Map<String, String>? headers,
    Duration? timeout,
    FlipPdfController? controller,
    String? title,
    bool showControls = true,
    bool autoHideControls = true,
    Duration controlsAutoHideDuration = const Duration(seconds: 4),
    SpreadMode spreadMode = SpreadMode.auto,
    Duration animationDuration = const Duration(milliseconds: 450),
    Curve animationCurve = Curves.easeInOutCubic,
    bool showSpineShadow = true,
    bool showPageShadow = true,
    Color backgroundColor = const Color(0xFF181818),
    Color pageBackgroundColor = Colors.white,
    Color accentColor = Colors.blueAccent,
    bool enableTapToFlip = true,
    bool enableSwipeToFlip = true,
    bool enableKeyboardNavigation = true,
    bool enableZoom = true,
    double minZoom = 1.0,
    double maxZoom = 4.0,
    bool enableTextSelection = true,
    Color textSelectionColor = const Color(0x662196F3),
    ValueChanged<String?>? onTextSelected,
    int maxCachedPages = 10,
    double? devicePixelRatio,
    ValueChanged<int>? onPageChanged,
    ValueChanged<int>? onDocumentLoaded,
    ValueChanged<Object>? onError,
    FlipPdfLoadingBuilder? loadingBuilder,
    FlipPdfErrorBuilder? errorBuilder,
    FlipPdfPageOverlayBuilder? pageOverlayBuilder,
    PdfPasswordProvider? passwordProvider,
  }) : this(
          key: key,
          source: PdfSource.network(url, headers: headers, timeout: timeout),
          controller: controller,
          title: title,
          showControls: showControls,
          autoHideControls: autoHideControls,
          controlsAutoHideDuration: controlsAutoHideDuration,
          spreadMode: spreadMode,
          animationDuration: animationDuration,
          animationCurve: animationCurve,
          showSpineShadow: showSpineShadow,
          showPageShadow: showPageShadow,
          backgroundColor: backgroundColor,
          pageBackgroundColor: pageBackgroundColor,
          accentColor: accentColor,
          enableTapToFlip: enableTapToFlip,
          enableSwipeToFlip: enableSwipeToFlip,
          enableKeyboardNavigation: enableKeyboardNavigation,
          enableZoom: enableZoom,
          minZoom: minZoom,
          maxZoom: maxZoom,
          enableTextSelection: enableTextSelection,
          textSelectionColor: textSelectionColor,
          onTextSelected: onTextSelected,
          maxCachedPages: maxCachedPages,
          devicePixelRatio: devicePixelRatio,
          onPageChanged: onPageChanged,
          onDocumentLoaded: onDocumentLoaded,
          onError: onError,
          loadingBuilder: loadingBuilder,
          errorBuilder: errorBuilder,
          pageOverlayBuilder: pageOverlayBuilder,
          passwordProvider: passwordProvider,
        );

  /// Creates a [FlipPdfViewer] that renders a PDF from raw in-memory [data] bytes.
  FlipPdfViewer.data(
    Uint8List data, {
    Key? key,
    String? sourceName,
    FlipPdfController? controller,
    String? title,
    bool showControls = true,
    bool autoHideControls = true,
    Duration controlsAutoHideDuration = const Duration(seconds: 4),
    SpreadMode spreadMode = SpreadMode.auto,
    Duration animationDuration = const Duration(milliseconds: 450),
    Curve animationCurve = Curves.easeInOutCubic,
    bool showSpineShadow = true,
    bool showPageShadow = true,
    Color backgroundColor = const Color(0xFF181818),
    Color pageBackgroundColor = Colors.white,
    Color accentColor = Colors.blueAccent,
    bool enableTapToFlip = true,
    bool enableSwipeToFlip = true,
    bool enableKeyboardNavigation = true,
    bool enableZoom = true,
    double minZoom = 1.0,
    double maxZoom = 4.0,
    bool enableTextSelection = true,
    Color textSelectionColor = const Color(0x662196F3),
    ValueChanged<String?>? onTextSelected,
    int maxCachedPages = 10,
    double? devicePixelRatio,
    ValueChanged<int>? onPageChanged,
    ValueChanged<int>? onDocumentLoaded,
    ValueChanged<Object>? onError,
    FlipPdfLoadingBuilder? loadingBuilder,
    FlipPdfErrorBuilder? errorBuilder,
    FlipPdfPageOverlayBuilder? pageOverlayBuilder,
    PdfPasswordProvider? passwordProvider,
  }) : this(
          key: key,
          source: PdfSource.data(data, sourceName: sourceName),
          controller: controller,
          title: title,
          showControls: showControls,
          autoHideControls: autoHideControls,
          controlsAutoHideDuration: controlsAutoHideDuration,
          spreadMode: spreadMode,
          animationDuration: animationDuration,
          animationCurve: animationCurve,
          showSpineShadow: showSpineShadow,
          showPageShadow: showPageShadow,
          backgroundColor: backgroundColor,
          pageBackgroundColor: pageBackgroundColor,
          accentColor: accentColor,
          enableTapToFlip: enableTapToFlip,
          enableSwipeToFlip: enableSwipeToFlip,
          enableKeyboardNavigation: enableKeyboardNavigation,
          enableZoom: enableZoom,
          minZoom: minZoom,
          maxZoom: maxZoom,
          enableTextSelection: enableTextSelection,
          textSelectionColor: textSelectionColor,
          onTextSelected: onTextSelected,
          maxCachedPages: maxCachedPages,
          devicePixelRatio: devicePixelRatio,
          onPageChanged: onPageChanged,
          onDocumentLoaded: onDocumentLoaded,
          onError: onError,
          loadingBuilder: loadingBuilder,
          errorBuilder: errorBuilder,
          pageOverlayBuilder: pageOverlayBuilder,
          passwordProvider: passwordProvider,
        );

  /// Creates a [FlipPdfViewer] that renders a PDF from an [assetPath].
  FlipPdfViewer.asset(
    String assetPath, {
    Key? key,
    FlipPdfController? controller,
    String? title,
    bool showControls = true,
    bool autoHideControls = true,
    Duration controlsAutoHideDuration = const Duration(seconds: 4),
    SpreadMode spreadMode = SpreadMode.auto,
    Duration animationDuration = const Duration(milliseconds: 450),
    Curve animationCurve = Curves.easeInOutCubic,
    bool showSpineShadow = true,
    bool showPageShadow = true,
    Color backgroundColor = const Color(0xFF181818),
    Color pageBackgroundColor = Colors.white,
    Color accentColor = Colors.blueAccent,
    bool enableTapToFlip = true,
    bool enableSwipeToFlip = true,
    bool enableKeyboardNavigation = true,
    bool enableZoom = true,
    double minZoom = 1.0,
    double maxZoom = 4.0,
    bool enableTextSelection = true,
    Color textSelectionColor = const Color(0x662196F3),
    ValueChanged<String?>? onTextSelected,
    int maxCachedPages = 10,
    double? devicePixelRatio,
    ValueChanged<int>? onPageChanged,
    ValueChanged<int>? onDocumentLoaded,
    ValueChanged<Object>? onError,
    FlipPdfLoadingBuilder? loadingBuilder,
    FlipPdfErrorBuilder? errorBuilder,
    FlipPdfPageOverlayBuilder? pageOverlayBuilder,
    PdfPasswordProvider? passwordProvider,
  }) : this(
          key: key,
          source: PdfSource.asset(assetPath),
          controller: controller,
          title: title,
          showControls: showControls,
          autoHideControls: autoHideControls,
          controlsAutoHideDuration: controlsAutoHideDuration,
          spreadMode: spreadMode,
          animationDuration: animationDuration,
          animationCurve: animationCurve,
          showSpineShadow: showSpineShadow,
          showPageShadow: showPageShadow,
          backgroundColor: backgroundColor,
          pageBackgroundColor: pageBackgroundColor,
          accentColor: accentColor,
          enableTapToFlip: enableTapToFlip,
          enableSwipeToFlip: enableSwipeToFlip,
          enableKeyboardNavigation: enableKeyboardNavigation,
          enableZoom: enableZoom,
          minZoom: minZoom,
          maxZoom: maxZoom,
          enableTextSelection: enableTextSelection,
          textSelectionColor: textSelectionColor,
          onTextSelected: onTextSelected,
          maxCachedPages: maxCachedPages,
          devicePixelRatio: devicePixelRatio,
          onPageChanged: onPageChanged,
          onDocumentLoaded: onDocumentLoaded,
          onError: onError,
          loadingBuilder: loadingBuilder,
          errorBuilder: errorBuilder,
          pageOverlayBuilder: pageOverlayBuilder,
          passwordProvider: passwordProvider,
        );

  /// Creates a [FlipPdfViewer] that renders a PDF from a local [filePath].
  FlipPdfViewer.file(
    String filePath, {
    Key? key,
    FlipPdfController? controller,
    String? title,
    bool showControls = true,
    bool autoHideControls = true,
    Duration controlsAutoHideDuration = const Duration(seconds: 4),
    SpreadMode spreadMode = SpreadMode.auto,
    Duration animationDuration = const Duration(milliseconds: 450),
    Curve animationCurve = Curves.easeInOutCubic,
    bool showSpineShadow = true,
    bool showPageShadow = true,
    Color backgroundColor = const Color(0xFF181818),
    Color pageBackgroundColor = Colors.white,
    Color accentColor = Colors.blueAccent,
    bool enableTapToFlip = true,
    bool enableSwipeToFlip = true,
    bool enableKeyboardNavigation = true,
    bool enableZoom = true,
    double minZoom = 1.0,
    double maxZoom = 4.0,
    bool enableTextSelection = true,
    Color textSelectionColor = const Color(0x662196F3),
    ValueChanged<String?>? onTextSelected,
    int maxCachedPages = 10,
    double? devicePixelRatio,
    ValueChanged<int>? onPageChanged,
    ValueChanged<int>? onDocumentLoaded,
    ValueChanged<Object>? onError,
    FlipPdfLoadingBuilder? loadingBuilder,
    FlipPdfErrorBuilder? errorBuilder,
    FlipPdfPageOverlayBuilder? pageOverlayBuilder,
    PdfPasswordProvider? passwordProvider,
  }) : this(
          key: key,
          source: PdfSource.file(filePath),
          controller: controller,
          title: title,
          showControls: showControls,
          autoHideControls: autoHideControls,
          controlsAutoHideDuration: controlsAutoHideDuration,
          spreadMode: spreadMode,
          animationDuration: animationDuration,
          animationCurve: animationCurve,
          showSpineShadow: showSpineShadow,
          showPageShadow: showPageShadow,
          backgroundColor: backgroundColor,
          pageBackgroundColor: pageBackgroundColor,
          accentColor: accentColor,
          enableTapToFlip: enableTapToFlip,
          enableSwipeToFlip: enableSwipeToFlip,
          enableKeyboardNavigation: enableKeyboardNavigation,
          enableZoom: enableZoom,
          minZoom: minZoom,
          maxZoom: maxZoom,
          enableTextSelection: enableTextSelection,
          textSelectionColor: textSelectionColor,
          onTextSelected: onTextSelected,
          maxCachedPages: maxCachedPages,
          devicePixelRatio: devicePixelRatio,
          onPageChanged: onPageChanged,
          onDocumentLoaded: onDocumentLoaded,
          onError: onError,
          loadingBuilder: loadingBuilder,
          errorBuilder: errorBuilder,
          pageOverlayBuilder: pageOverlayBuilder,
          passwordProvider: passwordProvider,
        );

  /// The source providing PDF bytes/document.
  final PdfSource source;

  /// Optional external controller. If omitted, an internal controller is managed.
  final FlipPdfController? controller;

  /// Optional document title displayed in the top bar.
  final String? title;

  /// Whether to display overlay controls (top/bottom toolbars).
  final bool showControls;

  /// Whether controls should auto-hide after inactivity.
  final bool autoHideControls;

  /// Inactivity timeout before hiding controls.
  final Duration controlsAutoHideDuration;

  /// Page spread presentation mode (auto, single, dual).
  final SpreadMode spreadMode;

  /// Duration of page turn animations.
  final Duration animationDuration;

  /// Curve of page turn animations.
  final Curve animationCurve;

  /// Whether to render a 3D crease/spine shadow along the binding.
  final bool showSpineShadow;

  /// Whether to render dynamic shadows on the turning page.
  final bool showPageShadow;

  /// Canvas background color surrounding the book.
  final Color backgroundColor;

  /// Color of the page sheets before rendering image.
  final Color pageBackgroundColor;

  /// Accent color for sliders and active indicators.
  final Color accentColor;

  /// Whether tapping the side margins flips pages.
  final bool enableTapToFlip;

  /// Whether dragging/swiping horizontally flips pages.
  final bool enableSwipeToFlip;

  /// Whether keyboard arrow keys navigate pages.
  final bool enableKeyboardNavigation;

  /// Whether zoom & pan gestures and buttons are enabled.
  final bool enableZoom;

  /// Minimum allowed zoom scale factor.
  final double minZoom;

  /// Maximum allowed zoom scale factor.
  final double maxZoom;

  /// Whether selectable text and copy-to-clipboard menu are enabled.
  final bool enableTextSelection;

  /// Color of text selection highlight boxes.
  final Color textSelectionColor;

  /// Callback fired when the user selects or changes selected text.
  final ValueChanged<String?>? onTextSelected;

  /// Maximum number of rasterized page images to keep in LRU cache.
  final int maxCachedPages;

  /// Scale factor for high-DPI rasterization. Defaults to [MediaQuery.devicePixelRatioOf].
  final double? devicePixelRatio;

  /// Callback fired whenever the current page changes.
  final ValueChanged<int>? onPageChanged;

  /// Callback fired when the document is parsed with total page count.
  final ValueChanged<int>? onDocumentLoaded;

  /// Callback fired if document loading fails.
  final ValueChanged<Object>? onError;

  /// Custom builder for loading indicator.
  final FlipPdfLoadingBuilder? loadingBuilder;

  /// Custom builder for error screen.
  final FlipPdfErrorBuilder? errorBuilder;

  /// Custom padding around the PDF book. Defaults to comfortable margins.
  final EdgeInsets? contentPadding;

  /// Custom builder to render overlays (widgets) on top of each page.
  final FlipPdfPageOverlayBuilder? pageOverlayBuilder;

  /// Optional password callback for encrypted PDFs.
  final PdfPasswordProvider? passwordProvider;

  @override
  State<FlipPdfViewer> createState() => _FlipPdfViewerState();
}

class _FlipPdfViewerState extends State<FlipPdfViewer> {
  late FlipPdfController _controller;
  bool _ownsController = false;

  PdfDocument? _document;
  PdfPageCache? _pageCache;
  bool _isLoading = true;
  Object? _error;
  bool _controlsVisible = true;
  int _lastReportedPage = 1;

  @override
  void initState() {
    super.initState();
    _initController();
    _loadDocument();
  }

  void _initController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = FlipPdfController(initialSpreadMode: widget.spreadMode);
      _ownsController = true;
    }

    _lastReportedPage = _controller.currentPage;
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant FlipPdfViewer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerChanged);
      if (_ownsController) {
        _controller.dispose();
      }
      _initController();
    }

    if (oldWidget.source != widget.source) {
      _loadDocument();
    }

    if (oldWidget.spreadMode != widget.spreadMode) {
      _controller.setSpreadMode(widget.spreadMode);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.detachPageCache();
    if (_ownsController) {
      _controller.dispose();
    }
    _pageCache?.dispose();
    _document?.dispose();
    super.dispose();
  }


  void _onControllerChanged() {
    if (!mounted) return;
    if (_controller.currentPage != _lastReportedPage) {
      _lastReportedPage = _controller.currentPage;
      widget.onPageChanged?.call(_lastReportedPage);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _loadDocument() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    _controller.updateLoadingState(true);

    try {
      _pageCache?.dispose();
      _document?.dispose();

      final doc = await widget.source.loadDocument(
        passwordProvider: widget.passwordProvider,
      );

      if (!mounted) {
        doc.dispose();
        return;
      }

      final pixelRatio = widget.devicePixelRatio ??
          (WidgetsBinding.instance.platformDispatcher.views.isNotEmpty
              ? WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio
              : 2.0);

      _document = doc;
      _pageCache = PdfPageCache(
        document: doc,
        maxCachedPages: widget.maxCachedPages,
        devicePixelRatio: pixelRatio,
      );

      _controller.attachPageCache(_pageCache!);
      _controller.updateDocumentReady(pageCount: doc.pages.length);
      widget.onDocumentLoaded?.call(doc.pages.length);


      setState(() {
        _isLoading = false;
      });
    } catch (e, st) {
      debugPrint('FlipPdfViewer failed to load document: $e\n$st');
      if (!mounted) return;
      _controller.updateError(e);
      widget.onError?.call(e);
      setState(() {
        _isLoading = false;
        _error = e;
      });
    }
  }

  void _toggleControls() {
    if (!widget.showControls) return;
    setState(() {
      _controlsVisible = !_controlsVisible;
    });
  }

  bool _determineIsDualPage(BoxConstraints constraints) {
    if (constraints.maxWidth < 600 || widget.spreadMode == SpreadMode.single) {
      return false;
    }
    switch (_controller.spreadMode) {
      case SpreadMode.single:
        return false;
      case SpreadMode.dual:
        return constraints.maxWidth >= 600;
      case SpreadMode.auto:
        final firstPage = _document?.pages.isNotEmpty == true ? _document!.pages.first : null;
        final isPdfLandscape = firstPage != null && (firstPage.width > firstPage.height);
        if (isPdfLandscape) {
          // Landscape PDF: Single page fills wide screen best
          return false;
        }
        // Portrait PDF on wide screen: 2 facing pages (open book)
        return constraints.maxWidth > constraints.maxHeight * 1.15 &&
            constraints.maxWidth >= 600;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return widget.loadingBuilder != null
          ? widget.loadingBuilder!(context)
          : Container(
              color: widget.backgroundColor,
              child: Center(
                child: CircularProgressIndicator(
                  color: widget.accentColor,
                ),
              ),
            );
    }

    if (_error != null || _document == null || _pageCache == null) {
      return widget.errorBuilder != null
          ? widget.errorBuilder!(context, _error ?? 'Failed to load document')
          : Container(
              color: widget.backgroundColor,
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load PDF',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$_error',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.accentColor,
                      ),
                      onPressed: _loadDocument,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDual = _determineIsDualPage(constraints);

        return Stack(
          children: [
            // Interactive 3D Flip Engine with Realistic Curl, Zoom & Pan, and Text Selection
            Positioned.fill(
              child: PageFlipWidget(
                controller: _controller,
                pageCache: _pageCache!,
                isDualPage: isDual,
                animationDuration: widget.animationDuration,
                animationCurve: widget.animationCurve,
                showSpineShadow: widget.showSpineShadow,
                showPageShadow: widget.showPageShadow,
                backgroundColor: widget.backgroundColor,
                pageBackgroundColor: widget.pageBackgroundColor,
                contentPadding: widget.contentPadding,
                enableTapToFlip: widget.enableTapToFlip,
                enableSwipeToFlip: widget.enableSwipeToFlip,
                enableKeyboardNavigation: widget.enableKeyboardNavigation,
                enableZoom: widget.enableZoom,
                minZoom: widget.minZoom,
                maxZoom: widget.maxZoom,
                enableTextSelection: widget.enableTextSelection,
                textSelectionColor: widget.textSelectionColor,
                onTextSelected: widget.onTextSelected,
                onTapCenter: _toggleControls,
                pageOverlayBuilder: widget.pageOverlayBuilder,
              ),
            ),

            // Top and Bottom Controls Overlay
            if (widget.showControls)
              Positioned.fill(
                child: FlipPdfControlsOverlay(
                  controller: _controller,
                  pageCache: _pageCache!,
                  visible: _controlsVisible,
                  title: widget.title,
                  accentColor: widget.accentColor,
                  showZoomControls: widget.enableZoom,
                  showTextSelectionToggle: widget.enableTextSelection,
                  onToggleVisibility: _toggleControls,
                ),
              ),
          ],
        );
      },
    );
  }
}
