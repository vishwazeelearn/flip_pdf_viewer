import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

/// Manages caching and rasterization of PDF pages for smooth 60fps flips.
class PdfPageCache {
  PdfPageCache({
    required this.document,
    this.maxCachedPages = 10,
    this.devicePixelRatio = 2.0,
  });

  final PdfDocument document;
  final int maxCachedPages;
  final double devicePixelRatio;

  final Map<int, ui.Image> _imageCache = {};
  final List<int> _lruOrder = [];
  final Map<int, Future<ui.Image?>> _pendingRenders = {};

  final Map<int, ui.Image> _thumbnailCache = {};
  final Map<int, Future<ui.Image?>> _pendingThumbnails = {};

  bool _isDisposed = false;

  /// Gets the total number of pages in the PDF.
  int get pageCount => document.pages.length;

  /// Retrieves a cached [ui.Image] if available, or renders it.
  Future<ui.Image?> getPageImage(
    int pageNumber, {
    required double targetWidth,
    required double targetHeight,
  }) async {
    if (_isDisposed) return null;
    if (pageNumber < 1 || pageNumber > pageCount) return null;

    if (_imageCache.containsKey(pageNumber)) {
      _touch(pageNumber);
      return _imageCache[pageNumber];
    }

    if (_pendingRenders.containsKey(pageNumber)) {
      return await _pendingRenders[pageNumber];
    }

    final renderFuture = _renderPage(
      pageNumber,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
    );
    _pendingRenders[pageNumber] = renderFuture;

    try {
      final image = await renderFuture;
      if (image != null && !_isDisposed) {
        _cacheImage(pageNumber, image);
      }
      return image;
    } finally {
      _pendingRenders.remove(pageNumber);
    }
  }

  /// Synchronously checks if a page is already rendered and in cache.
  ui.Image? getCachedImageSync(int pageNumber) {
    if (_imageCache.containsKey(pageNumber)) {
      _touch(pageNumber);
      return _imageCache[pageNumber];
    }
    return null;
  }

  /// Retrieves a cached small thumbnail [ui.Image] for grid/drawer view.
  Future<ui.Image?> getThumbnailImage(
    int pageNumber, {
    double targetWidth = 140,
    double targetHeight = 180,
  }) async {
    if (_isDisposed) return null;
    if (pageNumber < 1 || pageNumber > pageCount) return null;

    if (_thumbnailCache.containsKey(pageNumber)) {
      return _thumbnailCache[pageNumber];
    }

    if (_pendingThumbnails.containsKey(pageNumber)) {
      return await _pendingThumbnails[pageNumber];
    }

    final renderFuture = _renderThumbnail(
      pageNumber,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
    );
    _pendingThumbnails[pageNumber] = renderFuture;

    try {
      final image = await renderFuture;
      if (image != null && !_isDisposed) {
        _thumbnailCache[pageNumber] = image;
      }
      return image;
    } finally {
      _pendingThumbnails.remove(pageNumber);
    }
  }

  /// Synchronously checks if a thumbnail is in cache.
  ui.Image? getCachedThumbnailSync(int pageNumber) {
    return _thumbnailCache[pageNumber];
  }

  Future<ui.Image?> _renderThumbnail(
    int pageNumber, {
    required double targetWidth,
    required double targetHeight,
  }) async {
    if (_isDisposed) return null;

    try {
      final page = document.pages[pageNumber - 1];
      final scaleX = targetWidth / page.width;
      final scaleY = targetHeight / page.height;
      final scale = math.min(scaleX, scaleY).clamp(0.1, 1.0);

      final renderWidth = (page.width * scale * 1.5).round().clamp(60, 400);
      final renderHeight = (page.height * scale * 1.5).round().clamp(60, 600);

      final pageImage = await page.render(
        width: renderWidth,
        height: renderHeight,
        fullWidth: page.width * scale * 1.5,
        fullHeight: page.height * scale * 1.5,
      );

      if (pageImage == null || _isDisposed) return null;
      final image = await pageImage.createImage();
      pageImage.dispose();
      return image;
    } catch (e) {
      debugPrint('Error rendering PDF thumbnail page $pageNumber: $e');
      return null;
    }
  }

  /// Pre-fetches pages around the [currentPage] (e.g. currentPage +/- 2).
  void prefetchAdjacentPages(
    int currentPage, {
    required double targetWidth,
    required double targetHeight,
    int distance = 2,
  }) {
    if (_isDisposed) return;

    for (int i = 1; i <= distance; i++) {
      final next = currentPage + i;
      final prev = currentPage - i;

      if (next <= pageCount && !_imageCache.containsKey(next)) {
        getPageImage(next, targetWidth: targetWidth, targetHeight: targetHeight);
      }
      if (prev >= 1 && !_imageCache.containsKey(prev)) {
        getPageImage(prev, targetWidth: targetWidth, targetHeight: targetHeight);
      }
    }
  }

  Future<ui.Image?> _renderPage(
    int pageNumber, {
    required double targetWidth,
    required double targetHeight,
  }) async {
    if (_isDisposed) return null;

    try {
      final page = document.pages[pageNumber - 1];

      // Calculate pixel size for crisp, razor-sharp rendering on high-DPI screens and when zoomed
      final double effectivePixelRatio = math.max(devicePixelRatio, 2.0) * 2.0;
      final double scaleX = (targetWidth * effectivePixelRatio) / page.width;
      final double scaleY = (targetHeight * effectivePixelRatio) / page.height;
      final double scale = (scaleX > 0 && scaleY > 0)
          ? (scaleX > scaleY ? scaleX : scaleY).clamp(2.0, 5.0)
          : effectivePixelRatio.clamp(2.0, 5.0);

      final renderWidth = (page.width * scale).round().clamp(200, 6000);
      final renderHeight = (page.height * scale).round().clamp(200, 6000);

      final pageImage = await page.render(
        width: renderWidth,
        height: renderHeight,
        fullWidth: page.width * scale,
        fullHeight: page.height * scale,
      );

      if (pageImage == null || _isDisposed) return null;

      final image = await pageImage.createImage();
      pageImage.dispose();
      return image;
    } catch (e) {
      debugPrint('Error rendering PDF page $pageNumber: $e');
      return null;
    }
  }

  void _cacheImage(int pageNumber, ui.Image image) {
    if (_isDisposed) {
      try {
        image.dispose();
      } catch (_) {}
      return;
    }

    final maxCapacity = math.max(maxCachedPages, 12);
    if (_imageCache.length >= maxCapacity) {
      final oldestPage = _lruOrder.removeAt(0);
      final discarded = _imageCache.remove(oldestPage);
      try {
        discarded?.dispose();
      } catch (_) {}
    }

    _imageCache[pageNumber] = image;
    _touch(pageNumber);
  }

  void _touch(int pageNumber) {
    _lruOrder.remove(pageNumber);
    _lruOrder.add(pageNumber);
  }

  /// Clear all cached images and free resources.
  void dispose() {
    _isDisposed = true;
    for (final img in _imageCache.values) {
      try {
        img.dispose();
      } catch (_) {}
    }
    _imageCache.clear();
    _lruOrder.clear();
    _pendingRenders.clear();

    for (final img in _thumbnailCache.values) {
      try {
        img.dispose();
      } catch (_) {}
    }
    _thumbnailCache.clear();
    _pendingThumbnails.clear();
  }
}
