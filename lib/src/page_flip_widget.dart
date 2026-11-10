import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'flip_pdf_controller.dart';
import 'pdf_page_cache.dart';
import 'curl/turn_js_page_curl_widget.dart';
import 'text_selection/pdf_text_layer.dart';


/// Interactive 3D page flip widget rendering single-page or dual-page spread with realistic
/// curl shadows, specular highlights, zoom & pan, and text selection.
class PageFlipWidget extends StatefulWidget {
  const PageFlipWidget({
    super.key,
    required this.controller,
    required this.pageCache,
    this.isDualPage = false,
    this.animationDuration = const Duration(milliseconds: 480),
    this.animationCurve = Curves.easeInOutCubic,
    this.showSpineShadow = true,
    this.showPageShadow = true,
    this.backgroundColor = const Color(0xFF1E1E1E),
    this.pageBackgroundColor = Colors.white,
    this.enableTapToFlip = true,
    this.enableSwipeToFlip = true,
    this.enableKeyboardNavigation = true,
    this.enableZoom = true,
    this.minZoom = 1.0,
    this.maxZoom = 4.0,
    this.enableTextSelection = true,
    this.textSelectionColor = const Color(0x662196F3),
    this.contentPadding,
    this.onTextSelected,
    this.onTapCenter,
    this.pageOverlayBuilder,
  });

  final FlipPdfController controller;
  final PdfPageCache pageCache;
  final bool isDualPage;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool showSpineShadow;
  final bool showPageShadow;
  final Color backgroundColor;
  final Color pageBackgroundColor;
  final EdgeInsets? contentPadding;
  final bool enableTapToFlip;
  final bool enableSwipeToFlip;
  final bool enableKeyboardNavigation;
  final bool enableZoom;
  final double minZoom;
  final double maxZoom;
  final bool enableTextSelection;
  final Color textSelectionColor;
  final ValueChanged<String?>? onTextSelected;
  final VoidCallback? onTapCenter;
  final Widget Function(BuildContext context, int pageNumber, Size pageSize)? pageOverlayBuilder;

  @override
  State<PageFlipWidget> createState() => _PageFlipWidgetState();
}

class _PageFlipWidgetState extends State<PageFlipWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;
  late TransformationController _transformationController;

  // Navigation direction: +1 forward (turning next), -1 backward (turning prev)
  int _flipDirection = 0;
  int _animatingStartPage = 1;
  double _dragTouchYRatio = 0.85; // Default bottom-corner lift
  bool _isDragging = false;
  double _dragProgress = 0.0;
  int _activePointerCount = 0;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _transformationController.addListener(_onTransformationChanged);

    _animationController = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: widget.animationCurve,
    )..addListener(() {
        setState(() {});
      });

    widget.controller.attachNavigationHandler(_handleProgrammaticNavigation);
    widget.controller.attachZoomHandler(_handleProgrammaticZoom);
  }

  @override
  void didUpdateWidget(covariant PageFlipWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.detachNavigationHandler();
      oldWidget.controller.detachZoomHandler();
      widget.controller.attachNavigationHandler(_handleProgrammaticNavigation);
      widget.controller.attachZoomHandler(_handleProgrammaticZoom);
    }
    if (oldWidget.animationDuration != widget.animationDuration) {
      _animationController.duration = widget.animationDuration;
    }
  }

  @override
  void dispose() {
    widget.controller.detachNavigationHandler();
    widget.controller.detachZoomHandler();
    _transformationController.removeListener(_onTransformationChanged);
    _transformationController.dispose();
    _animationController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTransformationChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if ((widget.controller.zoomLevel - scale).abs() > 0.02) {
      widget.controller.updateZoomFromGesture(scale);
    }
  }

  void _handleProgrammaticZoom(double newZoom) {
    if (!mounted) return;
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    if ((currentScale - newZoom).abs() < 0.01) return;

    if ((newZoom - 1.0).abs() < 0.02) {
      _transformationController.value = Matrix4.identity();
      return;
    }

    final size = MediaQuery.sizeOf(context);
    final dx = (size.width / 2) * (1.0 - newZoom);
    final dy = (size.height / 2) * (1.0 - newZoom);

    final matrix = Matrix4.identity()
      ..translate(dx, dy)
      ..scale(newZoom);

    _transformationController.value = matrix;
  }

  Future<void> _handleProgrammaticNavigation(int targetPage, {bool animated = true}) async {
    if (!mounted || _animationController.isAnimating) return;

    final current = widget.controller.currentPage;
    if (targetPage == current) return;

    if (!animated) {
      widget.controller.updateCurrentPage(targetPage);
      setState(() {});
      return;
    }

    final forward = targetPage > current;
    setState(() {
      _animatingStartPage = current;
      _dragTouchYRatio = 0.85; // Organic corner curl for smooth automatic flips
      _flipDirection = forward ? 1 : -1;
    });

    try {
      await _animationController.forward(from: 0.0);
    } finally {
      if (mounted) {
        _flipDirection = 0;
        _animationController.value = 0.0;
        widget.controller.updateCurrentPage(targetPage);
        setState(() {});
      }
    }
  }

  void _onHorizontalDragStart(DragStartDetails details, double totalHeight) {
    if (_activePointerCount >= 2 ||
        !widget.enableSwipeToFlip ||
        _animationController.isAnimating ||
        widget.controller.isZoomed) {
      return;
    }
    _isDragging = true;
    _dragProgress = 0.0;
    _dragTouchYRatio = (details.localPosition.dy / (totalHeight > 0 ? totalHeight : 1.0)).clamp(0.1, 0.9);
    _animatingStartPage = widget.controller.currentPage;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details, double totalWidth, double totalHeight) {
    if (_activePointerCount >= 2 ||
        !_isDragging ||
        totalWidth <= 0 ||
        widget.controller.isZoomed) {
      return;
    }

    final pageWidth = widget.isDualPage ? (totalWidth / 2) : totalWidth;
    final delta = -details.primaryDelta! / pageWidth;
    _dragTouchYRatio = (details.localPosition.dy / (totalHeight > 0 ? totalHeight : 1.0)).clamp(0.1, 0.9);

    if (_flipDirection == 0) {
      if (delta > 0 && widget.controller.canGoToNextPage) {
        setState(() {
          _animatingStartPage = widget.controller.currentPage;
          _flipDirection = 1;
        });
      } else if (delta < 0 && widget.controller.canGoToPreviousPage) {
        setState(() {
          _animatingStartPage = widget.controller.currentPage;
          _flipDirection = -1;
        });
      }
    }

    if (_flipDirection != 0) {
      final change = _flipDirection == 1 ? delta : -delta;
      _dragProgress = (_dragProgress + change).clamp(0.0, 1.0);
      _animationController.value = _dragProgress;
    }
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (!_isDragging || widget.controller.isZoomed) return;
    _isDragging = false;

    final velocity = details.primaryVelocity ?? 0.0;
    final progress = _animationController.value;

    final isFlingForward = _flipDirection == 1 && velocity < -250;
    final isFlingBackward = _flipDirection == -1 && velocity > 250;
    final shouldComplete = progress > 0.35 || isFlingForward || isFlingBackward;

    if (shouldComplete && _flipDirection != 0) {
      final step = widget.isDualPage ? 2 : 1;
      final targetPage = _flipDirection == 1
          ? _animatingStartPage + step
          : _animatingStartPage - step;

      _animationController.forward().then((_) {
        if (mounted) {
          _flipDirection = 0;
          _animationController.value = 0.0;
          widget.controller.updateCurrentPage(targetPage);
          setState(() {});
        }
      });
    } else {
      _animationController.reverse().then((_) {
        if (mounted) {
          _flipDirection = 0;
          _animationController.value = 0.0;
          setState(() {});
        }
      });
    }
  }

  void _onHorizontalDragCancel() {
    if (!_isDragging || widget.controller.isZoomed) return;
    _isDragging = false;
    _flipDirection = 0;
    _dragProgress = 0.0;
    _animationController.reverse().then((_) {
      if (mounted) {
        _animationController.value = 0.0;
        setState(() {});
      }
    });
  }

  void _handleInteractionStart(ScaleStartDetails details, double totalHeight) {
    if (_activePointerCount > 1 ||
        details.pointerCount > 1 ||
        !widget.enableSwipeToFlip ||
        _animationController.isAnimating ||
        widget.controller.isZoomed) {
      return;
    }
    _isDragging = true;
    _dragProgress = 0.0;
    _dragTouchYRatio = (details.localFocalPoint.dy / (totalHeight > 0 ? totalHeight : 1.0)).clamp(0.1, 0.9);
    _animatingStartPage = widget.controller.currentPage;
  }

  void _handleInteractionUpdate(ScaleUpdateDetails details, double totalWidth, double totalHeight) {
    // If multi-touch or zoom gesture is detected, cancel any active flip drag immediately
    if (widget.controller.isZoomed ||
        _activePointerCount > 1 ||
        details.pointerCount > 1 ||
        (details.scale - 1.0).abs() > 0.02) {
      if (_isDragging) {
        _isDragging = false;
        _dragProgress = 0.0;
        _flipDirection = 0;
        _animationController.value = 0.0;
        setState(() {});
      }
      return;
    }

    if (totalWidth <= 0 || !widget.enableSwipeToFlip || _animationController.isAnimating) return;

    if (!_isDragging) {
      // Only initiate flip if horizontal movement dominates vertical movement
      if (details.focalPointDelta.dx.abs() < details.focalPointDelta.dy.abs() * 0.8) {
        return;
      }
      _isDragging = true;
      _dragProgress = 0.0;
      _dragTouchYRatio = (details.localFocalPoint.dy / (totalHeight > 0 ? totalHeight : 1.0)).clamp(0.1, 0.9);
      _animatingStartPage = widget.controller.currentPage;
    }

    final pageWidth = widget.isDualPage ? (totalWidth / 2) : totalWidth;
    final delta = -details.focalPointDelta.dx / pageWidth;
    _dragTouchYRatio = (details.localFocalPoint.dy / (totalHeight > 0 ? totalHeight : 1.0)).clamp(0.1, 0.9);

    if (_flipDirection == 0) {
      if (delta > 0 && widget.controller.canGoToNextPage) {
        setState(() {
          _animatingStartPage = widget.controller.currentPage;
          _flipDirection = 1;
        });
      } else if (delta < 0 && widget.controller.canGoToPreviousPage) {
        setState(() {
          _animatingStartPage = widget.controller.currentPage;
          _flipDirection = -1;
        });
      }
    }

    if (_flipDirection != 0) {
      final change = _flipDirection == 1 ? delta : -delta;
      _dragProgress = (_dragProgress + change).clamp(0.0, 1.0);
      _animationController.value = _dragProgress;
    }
  }

  void _handleInteractionEnd(ScaleEndDetails details) {
    if (!_isDragging || widget.controller.isZoomed) return;
    _isDragging = false;

    final velocity = details.velocity.pixelsPerSecond.dx;
    final progress = _animationController.value;

    final isFlingForward = _flipDirection == 1 && velocity < -250;
    final isFlingBackward = _flipDirection == -1 && velocity > 250;
    final shouldComplete = progress > 0.35 || isFlingForward || isFlingBackward;

    if (shouldComplete && _flipDirection != 0) {
      final step = widget.isDualPage ? 2 : 1;
      final targetPage = _flipDirection == 1
          ? _animatingStartPage + step
          : _animatingStartPage - step;

      _animationController.forward().then((_) {
        if (mounted) {
          _flipDirection = 0;
          _animationController.value = 0.0;
          widget.controller.updateCurrentPage(targetPage);
          setState(() {});
        }
      });
    } else {
      _animationController.reverse().then((_) {
        if (mounted) {
          _flipDirection = 0;
          _animationController.value = 0.0;
          setState(() {});
        }
      });
    }
  }

  void _handleDoubleTap(Offset localPos, Size bookSize) {
    if (!widget.enableZoom) return;

    if (widget.controller.isZoomed) {
      // Reset zoom
      _transformationController.value = Matrix4.identity();
      widget.controller.resetZoom();
    } else {
      // Zoom in 2.2x focused around tapped position
      const double targetScale = 2.2;
      final dx = -localPos.dx * (targetScale - 1);
      final dy = -localPos.dy * (targetScale - 1);

      final matrix = Matrix4.identity()
        ..translate(dx, dy)
        ..scale(targetScale);

      _transformationController.value = matrix;
      widget.controller.setZoomLevel(targetScale);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enableKeyboardNavigation || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.pageDown ||
        event.logicalKey == LogicalKeyboardKey.space) {
      widget.controller.nextPage();
      return KeyEventResult.handled;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.pageUp) {
      widget.controller.previousPage();
      return KeyEventResult.handled;
    } else if (event.logicalKey == LogicalKeyboardKey.home) {
      widget.controller.firstPage();
      return KeyEventResult.handled;
    } else if (event.logicalKey == LogicalKeyboardKey.end) {
      widget.controller.lastPage();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          // Determine the PDF page aspect ratio (width / height)
          final firstPage = widget.pageCache.document.pages.isNotEmpty
              ? widget.pageCache.document.pages.first
              : null;
          final double pageAspectRatio = (firstPage != null && firstPage.height > 0)
              ? (firstPage.width / firstPage.height)
              : 0.707; // standard A4 ratio

          final double bookAspectRatio = widget.isDualPage
              ? (pageAspectRatio * 2)
              : pageAspectRatio;

          // Available area leaving comfortable padding for top/bottom bars & drop shadow
          final double paddingH = widget.contentPadding != null
              ? widget.contentPadding!.horizontal / 2
              : (width > 800 ? 16.0 : 0.0);
          final double paddingV = widget.contentPadding != null
              ? widget.contentPadding!.vertical / 2
              : (height > 600 ? 16.0 : 0.0);
          final double maxBookWidth = (width - paddingH * 2).clamp(100.0, width);
          final double maxBookHeight = (height - paddingV * 2).clamp(100.0, height);

          double bookWidth;
          double bookHeight;

          if (maxBookWidth / maxBookHeight > bookAspectRatio) {
            // Height constrained: fill full vertical space
            bookHeight = maxBookHeight;
            bookWidth = bookHeight * bookAspectRatio;
          } else {
            // Width constrained: fill full horizontal space
            bookWidth = maxBookWidth;
            bookHeight = bookWidth / bookAspectRatio;
          }

          // Single page dimensions inside the book
          final double singlePageWidth = widget.isDualPage ? (bookWidth / 2) : bookWidth;
          final double singlePageHeight = bookHeight;

          // Notify controller about active spread presentation for navigation stepping
          widget.controller.setIsDualPageActive(widget.isDualPage);

          // Prefetch pages for butter-smooth animation
          widget.pageCache.prefetchAdjacentPages(
            widget.controller.currentPage,
            targetWidth: singlePageWidth,
            targetHeight: singlePageHeight,
          );

          Widget bookContent = Center(
            child: Container(
              width: bookWidth,
              height: bookHeight,
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.45),
                    blurRadius: 28,
                    spreadRadius: 2,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: widget.isDualPage
                  ? _buildDualPageLayout(bookWidth, bookHeight)
                  : _buildSinglePageLayout(bookWidth, bookHeight),
            ),
          );

          // Wrap in InteractiveViewer for smooth Zoom, Pan, and Page Flip gestures
          if (widget.enableZoom) {
            bookContent = InteractiveViewer(
              transformationController: _transformationController,
              minScale: widget.minZoom,
              maxScale: widget.maxZoom,
              panEnabled: widget.controller.isZoomed,
              scaleEnabled: true,
              clipBehavior: Clip.none,
              onInteractionStart: (details) =>
                  _handleInteractionStart(details, bookHeight),
              onInteractionUpdate: (details) =>
                  _handleInteractionUpdate(details, bookWidth, bookHeight),
              onInteractionEnd: _handleInteractionEnd,
              child: bookContent,
            );
          }

          return Container(
            color: widget.backgroundColor,
            width: width,
            height: height,
            child: Listener(
              onPointerDown: (event) {
                _activePointerCount++;
                if (_activePointerCount > 1 && _isDragging) {
                  _isDragging = false;
                  _dragProgress = 0.0;
                  _flipDirection = 0;
                  _animationController.value = 0.0;
                  setState(() {});
                }
              },
              onPointerUp: (event) {
                _activePointerCount = math.max(0, _activePointerCount - 1);
              },
              onPointerCancel: (event) {
                _activePointerCount = math.max(0, _activePointerCount - 1);
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (!widget.enableZoom &&
                        !widget.controller.isZoomed &&
                        widget.enableSwipeToFlip)
                    ? (d) => _onHorizontalDragStart(d, bookHeight)
                    : null,
                onHorizontalDragUpdate: (!widget.enableZoom &&
                        !widget.controller.isZoomed &&
                        widget.enableSwipeToFlip)
                    ? (d) => _onHorizontalDragUpdate(d, bookWidth, bookHeight)
                    : null,
                onHorizontalDragEnd: (!widget.enableZoom &&
                        !widget.controller.isZoomed &&
                        widget.enableSwipeToFlip)
                    ? _onHorizontalDragEnd
                    : null,
                onHorizontalDragCancel: (!widget.enableZoom &&
                        !widget.controller.isZoomed &&
                        widget.enableSwipeToFlip)
                    ? _onHorizontalDragCancel
                    : null,
                onDoubleTapDown: (details) =>
                    _handleDoubleTap(details.localPosition, Size(bookWidth, bookHeight)),
                onTapUp: (details) {
                  if (widget.controller.isZoomed) return;
                  if (!widget.enableTapToFlip) {
                    widget.onTapCenter?.call();
                    return;
                  }
                  final dx = details.localPosition.dx;
                  final edgeMargin = width * 0.18;

                  if (dx < edgeMargin) {
                    widget.controller.previousPage();
                  } else if (dx > width - edgeMargin) {
                    widget.controller.nextPage();
                  } else {
                    widget.onTapCenter?.call();
                  }
                },
                child: bookContent,
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // SINGLE PAGE FLIP
  // ==========================================
  Widget _buildSinglePageLayout(double width, double height) {
    final basePage = _flipDirection != 0 ? _animatingStartPage : widget.controller.currentPage;
    final progress = _animation.value;
    final size = Size(width, height);

    if (_flipDirection == 0) {
      return _buildPageItem(basePage, size);
    }

    final isForward = _flipDirection == 1;
    final frontPageNum = basePage;
    final backPageNum = isForward ? basePage + 1 : basePage - 1;
    final underneathPageNum = isForward ? basePage + 1 : basePage - 1;

    return TurnJsPageCurlWidget(
      pageSize: size,
      progress: progress,
      isForward: isForward,
      touchYRatio: _dragTouchYRatio,
      frontPage: _buildPageItem(frontPageNum, size, isFlippingLeaf: true),
      backPage: _buildPageItem(backPageNum, size, isFlippingLeaf: true),
      underneathPage: _buildPageItem(underneathPageNum, size),
      showShadow: widget.showPageShadow,
    );
  }

  // ==========================================
  // DUAL PAGE SPREAD FLIP (OPEN BOOK)
  // ==========================================
  Widget _buildDualPageLayout(double width, double height) {
    final halfWidth = width / 2;
    final pageSize = Size(halfWidth, height);
    final totalSize = Size(width, height);
    final basePage = _flipDirection != 0 ? _animatingStartPage : widget.controller.currentPage;
    final leftPageNum = (basePage.isOdd) ? basePage - 1 : basePage;
    final rightPageNum = leftPageNum + 1;
    final progress = _animation.value;

    if (_flipDirection == 0) {
      return Stack(
        children: [
          Row(
            children: [
              SizedBox(
                width: halfWidth,
                height: height,
                child: _buildPageItem(leftPageNum, pageSize),
              ),
              SizedBox(
                width: halfWidth,
                height: height,
                child: _buildPageItem(rightPageNum, pageSize),
              ),
            ],
          ),
          if (widget.showSpineShadow)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CenterSpinePainter(),
                ),
              ),
            ),
        ],
      );
    }

    final isForward = _flipDirection == 1;

    // Destination spread shown when turn completes
    final Widget destinationSpread = Row(
      children: [
        SizedBox(
          width: halfWidth,
          height: height,
          child: _buildPageItem(
            isForward ? rightPageNum + 1 : leftPageNum - 2,
            pageSize,
          ),
        ),
        SizedBox(
          width: halfWidth,
          height: height,
          child: _buildPageItem(
            isForward ? rightPageNum + 2 : leftPageNum - 1,
            pageSize,
          ),
        ),
      ],
    );

    // Build the 3 dual-spread layers:
    // 1. Underneath base spread revealed as the page turns
    final Widget underneathSpread = Row(
      children: [
        SizedBox(
          width: halfWidth,
          height: height,
          child: _buildPageItem(
            isForward ? leftPageNum : leftPageNum - 2,
            pageSize,
          ),
        ),
        SizedBox(
          width: halfWidth,
          height: height,
          child: _buildPageItem(
            isForward ? rightPageNum + 2 : rightPageNum,
            pageSize,
          ),
        ),
      ],
    );

    // 2. Front spread before peeling
    final Widget frontSpread = Row(
      children: [
        SizedBox(
          width: halfWidth,
          height: height,
          child: _buildPageItem(leftPageNum, pageSize, isFlippingLeaf: true),
        ),
        SizedBox(
          width: halfWidth,
          height: height,
          child: _buildPageItem(rightPageNum, pageSize, isFlippingLeaf: true),
        ),
      ],
    );

    // 3. Back spread on the turned flap
    final Widget backSpread = isForward
        ? Row(
            children: [
              SizedBox(
                width: halfWidth,
                height: height,
                child: _buildPageItem(rightPageNum + 1, pageSize, isFlippingLeaf: true),
              ),
              SizedBox(
                width: halfWidth,
                height: height,
                child: _buildPageItem(0, pageSize), // Outside book bounds
              ),
            ],
          )
        : Row(
            children: [
              SizedBox(
                width: halfWidth,
                height: height,
                child: _buildPageItem(0, pageSize), // Outside book bounds
              ),
              SizedBox(
                width: halfWidth,
                height: height,
                child: _buildPageItem(leftPageNum - 1, pageSize, isFlippingLeaf: true),
              ),
            ],
          );

    return Stack(
      children: [
        TurnJsPageCurlWidget(
          pageSize: totalSize,
          progress: progress,
          isForward: isForward,
          isDual: true,
          touchYRatio: _dragTouchYRatio,
          frontPage: frontSpread,
          backPage: backSpread,
          underneathPage: underneathSpread,
          destinationPage: destinationSpread,
          showShadow: widget.showPageShadow,
        ),
        if (widget.showSpineShadow)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _CenterSpinePainter(),
              ),
            ),
          ),
      ],
    );
  }


  // ==========================================
  // INDIVIDUAL PAGE ITEM BUILDER (IMAGE + TEXT SELECTION)
  // ==========================================
  Widget _buildPageItem(int pageNumber, Size pageSize, {bool isFlippingLeaf = false}) {
    if (pageNumber < 1 || pageNumber > widget.controller.pageCount) {
      // Empty placeholder (e.g. inside cover before page 1 or after last page)
      return Container(
        key: ValueKey('empty_page_$pageNumber'),
        color: widget.pageBackgroundColor,
        child: Center(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black12, width: 0.5),
            ),
          ),
        ),
      );
    }

    final cachedImage = widget.pageCache.getCachedImageSync(pageNumber);
    final pageDoc = (pageNumber >= 1 && pageNumber <= widget.pageCache.document.pages.length)
        ? widget.pageCache.document.pages[pageNumber - 1]
        : null;

    final enableTextOnThisPage = widget.enableTextSelection &&
        widget.controller.enableTextSelection &&
        !isFlippingLeaf &&
        _flipDirection == 0 &&
        pageDoc != null;

    if (cachedImage != null) {
      return Container(
        key: ValueKey('page_$pageNumber'),
        color: widget.pageBackgroundColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RawImage(
              image: cachedImage,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              alignment: Alignment.center,
            ),
            if (enableTextOnThisPage)
              PdfTextLayer(
                page: pageDoc,
                pageSize: pageSize,
                enabled: true,
                selectionColor: widget.textSelectionColor,
                onSelectionChanged: widget.onTextSelected,
              ),
            if (widget.pageOverlayBuilder != null)
              widget.pageOverlayBuilder!(context, pageNumber, pageSize),
          ],
        ),
      );
    }

    return Container(
      key: ValueKey('page_$pageNumber'),
      color: widget.pageBackgroundColor,
      child: FutureBuilder<ui.Image?>(
        key: ValueKey('future_page_$pageNumber'),
        future: widget.pageCache.getPageImage(
          pageNumber,
          targetWidth: pageSize.width,
          targetHeight: pageSize.height,
        ),
        builder: (context, snapshot) {
          final image = snapshot.data;

          if (image != null) {
            return Stack(
              fit: StackFit.expand,
              children: [
                RawImage(
                  image: image,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  alignment: Alignment.center,
                ),
                if (enableTextOnThisPage)
                  PdfTextLayer(
                    page: pageDoc,
                    pageSize: pageSize,
                    enabled: true,
                    selectionColor: widget.textSelectionColor,
                    onSelectionChanged: widget.onTextSelected,
                  ),
                if (widget.pageOverlayBuilder != null)
                  widget.pageOverlayBuilder!(context, pageNumber, pageSize),
              ],
            );
          }

          return const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
      ),
    );
  }
}

/// Draws a subtle gradient along the center vertical spine of the book spread.
class _CenterSpinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final midX = size.width / 2;
    const spineWidth = 36.0;

    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(midX - spineWidth / 2, 0),
        Offset(midX + spineWidth / 2, 0),
        [
          Colors.black.withOpacity(0.0),
          Colors.black.withOpacity(0.08),
          Colors.black.withOpacity(0.35),
          Colors.black.withOpacity(0.08),
          Colors.black.withOpacity(0.0),
        ],
        [0.0, 0.35, 0.5, 0.65, 1.0],
      );

    canvas.drawRect(
      Rect.fromLTRB(midX - spineWidth / 2, 0, midX + spineWidth / 2, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


