import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

/// Represents a selected text span on a PDF page.
class PdfSelectedTextSpan {
  const PdfSelectedTextSpan({
    required this.pageNumber,
    required this.startIndex,
    required this.endIndex,
    required this.selectedText,
    required this.rects,
  });

  final int pageNumber;
  final int startIndex;
  final int endIndex;
  final String selectedText;
  final List<Rect> rects;
}

/// Overlay widget that extracts structured text from a [PdfPage] and enables
/// mouse/touch text selection, highlight boxes, and copy-to-clipboard menu.
class PdfTextLayer extends StatefulWidget {
  const PdfTextLayer({
    super.key,
    required this.page,
    required this.pageSize,
    this.enabled = true,
    this.selectionColor = const Color(0x662196F3),
    this.onSelectionChanged,
  });

  final PdfPage page;
  final Size pageSize;
  final bool enabled;
  final Color selectionColor;
  final ValueChanged<String?>? onSelectionChanged;

  @override
  State<PdfTextLayer> createState() => _PdfTextLayerState();
}

class _PdfTextLayerState extends State<PdfTextLayer> {
  PdfPageText? _pageText;
  bool _isLoading = true;

  int? _selectionStartIndex;
  int? _selectionEndIndex;
  List<Rect> _highlightRects = [];
  String? _selectedText;

  Offset? _dragStartPos;
  OverlayEntry? _contextMenuOverlay;

  @override
  void initState() {
    super.initState();
    _loadText();
  }

  @override
  void didUpdateWidget(covariant PdfTextLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.pageNumber != widget.page.pageNumber) {
      _clearSelection();
      _loadText();
    } else if (oldWidget.pageSize != widget.pageSize) {
      _recalculateHighlightRects();
    }
    if (!widget.enabled && oldWidget.enabled) {
      _clearSelection();
    }
  }

  @override
  void dispose() {
    _removeContextMenu();
    super.dispose();
  }

  Future<void> _loadText() async {
    setState(() => _isLoading = true);
    try {
      final text = await widget.page.loadStructuredText();
      if (mounted) {
        setState(() {
          _pageText = text;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _clearSelection() {
    _removeContextMenu();
    if (_selectionStartIndex != null || _selectionEndIndex != null) {
      setState(() {
        _selectionStartIndex = null;
        _selectionEndIndex = null;
        _highlightRects = [];
        _selectedText = null;
      });
      widget.onSelectionChanged?.call(null);
    }
  }

  /// Converts a point in Flutter page coordinates to character index in [PdfPageText].
  int? _hitTestCharIndex(Offset localPos) {
    if (_pageText == null || widget.page.width <= 0 || widget.page.height <= 0) {
      return null;
    }

    final scaleX = widget.pageSize.width / widget.page.width;
    final scaleY = widget.pageSize.height / widget.page.height;

    // Convert Flutter position (top-left origin) to PDF position (bottom-left origin)
    final pdfX = localPos.dx / scaleX;
    final pdfY = widget.page.height - (localPos.dy / scaleY);

    int? closestIndex;
    double closestDistance = double.infinity;

    for (final fragment in _pageText!.fragments) {
      // Quick bounds check
      final b = fragment.bounds;
      if (pdfX >= b.left - 10 &&
          pdfX <= b.right + 10 &&
          pdfY >= b.bottom - 10 &&
          pdfY <= b.top + 10) {
        for (int i = 0; i < fragment.charRects.length; i++) {
          final cr = fragment.charRects[i];
          final charIdx = fragment.index + i;

          if (pdfX >= cr.left && pdfX <= cr.right && pdfY >= cr.bottom && pdfY <= cr.top) {
            return charIdx;
          }

          // Compute distance to center of char
          final midX = (cr.left + cr.right) / 2;
          final midY = (cr.bottom + cr.top) / 2;
          final dist = (pdfX - midX) * (pdfX - midX) + (pdfY - midY) * (pdfY - midY);
          if (dist < closestDistance && dist < 400) {
            closestDistance = dist;
            closestIndex = charIdx;
          }
        }
      }
    }

    return closestIndex;
  }

  void _updateSelection(int start, int end, {Offset? menuPos}) {
    if (_pageText == null) return;

    final textLen = _pageText!.fullText.length;
    final actualStart = math.min(start, end).clamp(0, textLen);
    final actualEnd = math.max(start, end).clamp(0, textLen);

    if (actualStart == actualEnd) {
      _clearSelection();
      return;
    }

    final selected = _pageText!.fullText.substring(actualStart, actualEnd);
    final rects = _computeRectsForRange(actualStart, actualEnd);

    setState(() {
      _selectionStartIndex = actualStart;
      _selectionEndIndex = actualEnd;
      _selectedText = selected;
      _highlightRects = rects;
    });

    widget.onSelectionChanged?.call(selected);

    if (menuPos != null && selected.trim().isNotEmpty) {
      _showContextMenu(menuPos);
    }
  }

  List<Rect> _computeRectsForRange(int start, int end) {
    if (_pageText == null) return [];

    final scaleX = widget.pageSize.width / widget.page.width;
    final scaleY = widget.pageSize.height / widget.page.height;
    final List<Rect> result = [];

    for (final fragment in _pageText!.fragments) {
      final fragStart = fragment.index;
      final fragEnd = fragment.index + fragment.length;

      if (fragEnd <= start || fragStart >= end) continue;

      final overlapStart = math.max(start, fragStart) - fragStart;
      final overlapEnd = math.min(end, fragEnd) - fragStart;

      for (int i = overlapStart; i < overlapEnd && i < fragment.charRects.length; i++) {
        final cr = fragment.charRects[i];
        final flutterLeft = cr.left * scaleX;
        final flutterTop = (widget.page.height - cr.top) * scaleY;
        final flutterWidth = cr.width * scaleX;
        final flutterHeight = cr.height * scaleY;

        result.add(Rect.fromLTWH(flutterLeft, flutterTop, flutterWidth, flutterHeight));
      }
    }

    return _mergeContinuousRects(result);
  }

  List<Rect> _mergeContinuousRects(List<Rect> rects) {
    if (rects.isEmpty) return [];
    final List<Rect> merged = [];
    Rect current = rects.first;

    for (int i = 1; i < rects.length; i++) {
      final next = rects[i];
      // If on same line (similar top and height) and touching/close horizontally
      if ((current.top - next.top).abs() < 4 &&
          (current.height - next.height).abs() < 4 &&
          next.left >= current.left - 2 &&
          next.left <= current.right + 6) {
        current = Rect.fromLTRB(
          current.left,
          math.min(current.top, next.top),
          math.max(current.right, next.right),
          math.max(current.bottom, next.bottom),
        );
      } else {
        merged.add(current);
        current = next;
      }
    }
    merged.add(current);
    return merged;
  }

  void _recalculateHighlightRects() {
    if (_selectionStartIndex != null && _selectionEndIndex != null) {
      setState(() {
        _highlightRects = _computeRectsForRange(
          _selectionStartIndex!,
          _selectionEndIndex!,
        );
      });
    }
  }

  void _showContextMenu(Offset globalPos) {
    _removeContextMenu();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null || _selectedText == null) return;

    _contextMenuOverlay = OverlayEntry(
      builder: (ctx) {
        return Positioned(
          left: (globalPos.dx - 60).clamp(16.0, MediaQuery.sizeOf(ctx).width - 140),
          top: (globalPos.dy - 50).clamp(40.0, MediaQuery.sizeOf(ctx).height - 60),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            color: const Color(0xFF2C2C2C),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    if (_selectedText != null) {
                      Clipboard.setData(ClipboardData(text: _selectedText!));
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied text to clipboard'),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                    _clearSelection();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Copy',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, height: 20, color: Colors.white24),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70, size: 16),
                  onPressed: _clearSelection,
                  tooltip: 'Dismiss',
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        );
      },
    );

    overlay.insert(_contextMenuOverlay!);
  }

  void _removeContextMenu() {
    _contextMenuOverlay?.remove();
    _contextMenuOverlay = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || _isLoading || _pageText == null) {
      return const SizedBox.expand();
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanDown: (details) {
        _dragStartPos = details.localPosition;
        _removeContextMenu();
      },
      onPanStart: (details) {
        final idx = _hitTestCharIndex(details.localPosition);
        if (idx != null) {
          _updateSelection(idx, idx + 1);
        }
      },
      onPanUpdate: (details) {
        if (_dragStartPos == null) return;
        final startIdx = _hitTestCharIndex(_dragStartPos!);
        final currentIdx = _hitTestCharIndex(details.localPosition);
        if (startIdx != null && currentIdx != null) {
          _updateSelection(startIdx, currentIdx);
        }
      },
      onPanEnd: (details) {
        if (_selectedText != null && _selectedText!.isNotEmpty) {
          final renderBox = context.findRenderObject() as RenderBox?;
          if (renderBox != null && _dragStartPos != null) {
            final globalPos = renderBox.localToGlobal(_dragStartPos!);
            _showContextMenu(globalPos);
          }
        }
      },
      onDoubleTapDown: (details) {
        // Double-tap selects the whole word
        final idx = _hitTestCharIndex(details.localPosition);
        if (idx != null && _pageText != null) {
          final full = _pageText!.fullText;
          int start = idx;
          int end = idx;

          while (start > 0 && !RegExp(r'\s').hasMatch(full[start - 1])) {
            start--;
          }
          while (end < full.length && !RegExp(r'\s').hasMatch(full[end])) {
            end++;
          }

          final renderBox = context.findRenderObject() as RenderBox?;
          final globalPos = renderBox?.localToGlobal(details.localPosition) ?? details.globalPosition;
          _updateSelection(start, end, menuPos: globalPos);
        }
      },
      child: CustomPaint(
        painter: _PdfSelectionPainter(
          rects: _highlightRects,
          selectionColor: widget.selectionColor,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PdfSelectionPainter extends CustomPainter {
  _PdfSelectionPainter({
    required this.rects,
    required this.selectionColor,
  });

  final List<Rect> rects;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (rects.isEmpty) return;

    final paint = Paint()
      ..color = selectionColor
      ..style = PaintingStyle.fill;

    for (final rect in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(1), const Radius.circular(2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PdfSelectionPainter oldDelegate) {
    return oldDelegate.rects != rects || oldDelegate.selectionColor != selectionColor;
  }
}
