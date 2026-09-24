import 'package:flutter/material.dart';
import '../flip_pdf_controller.dart';
import '../pdf_page_cache.dart';
import 'thumbnail_drawer.dart';

/// Overlay toolbar displaying page navigation controls, slider, zoom controls, and spread toggles.
class FlipPdfControlsOverlay extends StatelessWidget {
  const FlipPdfControlsOverlay({
    super.key,
    required this.controller,
    required this.pageCache,
    required this.visible,
    this.title,
    this.accentColor = Colors.blueAccent,
    this.showZoomControls = true,
    this.showTextSelectionToggle = true,
    this.onToggleVisibility,
  });

  final FlipPdfController controller;
  final PdfPageCache pageCache;
  final bool visible;
  final String? title;
  final Color accentColor;
  final bool showZoomControls;
  final bool showTextSelectionToggle;
  final VoidCallback? onToggleVisibility;

  void _showJumpToPageDialog(BuildContext context) {
    final textController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2C2C2C),
          title: const Text(
            'Jump to Page',
            style: TextStyle(color: Colors.white),
          ),
          content: TextField(
            controller: textController,
            keyboardType: TextInputType.number,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter page (1 - ${controller.pageCount})',
              hintStyle: const TextStyle(color: Colors.white38),
              enabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white30),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: accentColor),
              ),
            ),
            onSubmitted: (val) {
              final page = int.tryParse(val);
              if (page != null) {
                controller.goToPage(page);
                Navigator.of(dialogContext).pop();
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
              ),
              onPressed: () {
                final page = int.tryParse(textController.text);
                if (page != null) {
                  controller.goToPage(page);
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('Go', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 250),
      child: IgnorePointer(
        ignoring: !visible,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Bar
            _buildTopBar(context),

            // Bottom Bar
            _buildBottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final zoomPercent = (controller.zoomLevel * 100).round();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black87, Colors.transparent],
        ),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 8,
        left: 16,
        right: 16,
        bottom: 16,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (title != null)
            Expanded(
              child: Text(
                title!,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            const Spacer(),
        

          // Text selection toggle
          if (showTextSelectionToggle)
            IconButton(
              tooltip: controller.enableTextSelection
                  ? 'Text Selection Enabled'
                  : 'Text Selection Disabled',
              icon: Icon(
                Icons.text_fields_rounded,
                color: controller.enableTextSelection ? accentColor : Colors.white54,
              ),
              onPressed: () {
                controller.setTextSelectionEnabled(!controller.enableTextSelection);
              },
            ),

          // Zoom Controls
          if (showZoomControls) ...[
            IconButton(
              tooltip: 'Zoom Out',
              icon: const Icon(Icons.zoom_out, color: Colors.white),
              onPressed: controller.zoomLevel > 1.0 ? () => controller.zoomOut() : null,
            ),
            GestureDetector(
              onTap: () => controller.resetZoom(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: controller.isZoomed ? accentColor.withValues(alpha: 0.3) : Colors.white12,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$zoomPercent%',
                  style: TextStyle(
                    color: controller.isZoomed ? accentColor : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Zoom In',
              icon: const Icon(Icons.zoom_in, color: Colors.white),
              onPressed: controller.zoomLevel < 4.0 ? () => controller.zoomIn() : null,
            ),
          ],

          // Spread Mode Toggle
          // IconButton(
          //   tooltip: 'Toggle Spread Mode',
          //   icon: Icon(
          //     controller.spreadMode == SpreadMode.dual
          //         ? Icons.menu_book
          //         : Icons.auto_stories,
          //     color: Colors.white,
          //   ),
          //   onPressed: () {
          //     if (controller.spreadMode == SpreadMode.dual) {
          //       controller.setSpreadMode(SpreadMode.single);
          //     } else {
          //       controller.setSpreadMode(SpreadMode.dual);
          //     }
          //   },
          // ),

          // Thumbnails Button
          // IconButton(
          //   tooltip: 'Thumbnails',
          //   icon: const Icon(Icons.grid_view_rounded, color: Colors.white),
          //   onPressed: () {
          //     FlipPdfThumbnailPicker.show(
          //       context,
          //       controller: controller,
          //       pageCache: pageCache,
          //       accentColor: accentColor,
          //     );
          //   },
          // ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final pageCount = controller.pageCount;
    final currentPage = controller.currentPage;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.black87, Colors.transparent],
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 12,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Slider row
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, color: Colors.white, size: 28),
                onPressed: controller.canGoToPreviousPage
                    ? () => controller.previousPage()
                    : null,
              ),
              Spacer(),
              /* Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: accentColor,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                    overlayColor: accentColor.withValues(alpha: 0.2),
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                  ),
                  child: Slider(
                    value: currentPage.toDouble().clamp(1.0, mathMax(1, pageCount).toDouble()),
                    min: 1.0,
                    max: mathMax(1, pageCount).toDouble(),
                    divisions: pageCount > 1 ? pageCount - 1 : 1,
                    onChanged: (val) {
                      controller.goToPage(val.round(), animated: false);
                    },
                  ),
                ),
              ), */
              IconButton(
                icon: const Icon(Icons.chevron_right, color: Colors.white, size: 28),
                onPressed: controller.canGoToNextPage
                    ? () => controller.nextPage()
                    : null,
              ),
            ],
          ),

          // Page counter and Jump button
          // GestureDetector(
          //   onTap: () => _showJumpToPageDialog(context),
          //   child: Container(
          //     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          //     decoration: BoxDecoration(
          //       color: Colors.white12,
          //       borderRadius: BorderRadius.circular(16),
          //     ),
          //     child: Text(
          //       'Page $currentPage of $pageCount',
          //       style: const TextStyle(
          //         color: Colors.white,
          //         fontSize: 13,
          //         fontWeight: FontWeight.w500,
          //       ),
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }

  int mathMax(int a, int b) => a > b ? a : b;
}
