import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../flip_pdf_controller.dart';
import '../pdf_page_cache.dart';

/// Modal bottom sheet or dialog displaying all PDF page thumbnails.
class FlipPdfThumbnailPicker extends StatelessWidget {
  const FlipPdfThumbnailPicker({
    super.key,
    required this.controller,
    required this.pageCache,
    this.accentColor = Colors.blueAccent,
  });

  final FlipPdfController controller;
  final PdfPageCache pageCache;
  final Color accentColor;

  static Future<void> show(
    BuildContext context, {
    required FlipPdfController controller,
    required PdfPageCache pageCache,
    Color accentColor = Colors.blueAccent,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => FlipPdfThumbnailPicker(
        controller: controller,
        pageCache: pageCache,
        accentColor: accentColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageCount = controller.pageCount;
    final currentPage = controller.currentPage;

    return SafeArea(
      child: Container(
        height: 380,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Page Thumbnails',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GridView.builder(
                scrollDirection: Axis.horizontal,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.4,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: pageCount,
                itemBuilder: (context, index) {
                  final pageNum = index + 1;
                  final isSelected = pageNum == currentPage;
      
                  return GestureDetector(
                    onTap: () {
                      controller.goToPage(pageNum);
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isSelected ? accentColor : Colors.white24,
                          width: isSelected ? 2.5 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                              child: FutureBuilder<ui.Image?>(
                                future: pageCache.getThumbnailImage(
                                  pageNum,
                                  targetWidth: 140,
                                  targetHeight: 180,
                                ),
                                initialData: pageCache.getCachedThumbnailSync(pageNum),
                                builder: (context, snapshot) {
                                  final img = snapshot.data;
                                  if (img != null) {
                                    return RawImage(
                                      image: img,
                                      fit: BoxFit.contain,
                                    );
                                  }
                                  return const Center(
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.5,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            color: isSelected
                                ? accentColor.withValues(alpha: 0.25)
                                : Colors.black45,
                            child: Text(
                              '$pageNum',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isSelected ? accentColor : Colors.white70,
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
