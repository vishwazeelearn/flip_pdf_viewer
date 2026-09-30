import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:flip_pdf_viewer/flip_pdf_viewer.dart';

void main() {
  group('PdfSource tests', () {
    test('PdfSource.network initializes properly', () {
      final source = PdfSource.network(
        'https://example.com/sample.pdf',
        headers: {'Authorization': 'Bearer token'},
      );
      expect(source.type, PdfSourceType.network);
    });

    test('PdfSource.data initializes with bytes', () async {
      final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final source = PdfSource.data(bytes, sourceName: 'test.pdf');
      expect(source.type, PdfSourceType.data);
      expect(await source.getBytes(), bytes);
    });

    test('PdfSource.asset initializes properly', () {
      const path = 'assets/sample.pdf';
      final source = PdfSource.asset(path);
      expect(source.type, PdfSourceType.asset);
    });

    test('PdfSource.file initializes properly', () {
      const path = '/tmp/sample.pdf';
      final source = PdfSource.file(path);
      expect(source.type, PdfSourceType.file);
    });
  });

  group('FlipPdfController tests', () {
    test('initial state and ready update', () {
      final controller = FlipPdfController(initialPage: 1);
      expect(controller.currentPage, 1);
      expect(controller.pageCount, 0);
      expect(controller.isReady, false);
      expect(controller.isLoading, true);

      controller.updateDocumentReady(pageCount: 10);
      expect(controller.pageCount, 10);
      expect(controller.isReady, true);
      expect(controller.isLoading, false);
      expect(controller.canGoToNextPage, true);
      expect(controller.canGoToPreviousPage, false);
    });

    test('navigation and page bounds clamping', () async {
      final controller = FlipPdfController();
      controller.updateDocumentReady(pageCount: 5);

      // Go to page 3
      await controller.goToPage(3, animated: false);
      expect(controller.currentPage, 3);
      expect(controller.canGoToNextPage, true);
      expect(controller.canGoToPreviousPage, true);

      // Clamp max
      await controller.goToPage(100, animated: false);
      expect(controller.currentPage, 5);
      expect(controller.canGoToNextPage, false);

      // Clamp min
      await controller.goToPage(-10, animated: false);
      expect(controller.currentPage, 1);
      expect(controller.canGoToPreviousPage, false);

      // Next / Previous
      await controller.nextPage(animated: false);
      expect(controller.currentPage, 2);

      await controller.previousPage(animated: false);
      expect(controller.currentPage, 1);

      // Last page & First page
      await controller.lastPage(animated: false);
      expect(controller.currentPage, 5);

      await controller.firstPage(animated: false);
      expect(controller.currentPage, 1);
    });

    test('Spread mode and zoom level updates', () {
      final controller = FlipPdfController();
      expect(controller.spreadMode, SpreadMode.auto);

      controller.setSpreadMode(SpreadMode.dual);
      expect(controller.spreadMode, SpreadMode.dual);

      controller.setSpreadMode(SpreadMode.single);
      expect(controller.spreadMode, SpreadMode.single);

      // Zoom
      expect(controller.zoomLevel, 1.0);
      expect(controller.isZoomed, false);

      controller.zoomIn();
      expect(controller.zoomLevel, 1.5);
      expect(controller.isZoomed, true);

      controller.zoomOut();
      expect(controller.zoomLevel, 1.0);
      expect(controller.isZoomed, false);

      controller.setZoomLevel(3.0);
      expect(controller.zoomLevel, 3.0);
      expect(controller.isZoomed, true);

      controller.resetZoom();
      expect(controller.zoomLevel, 1.0);
      expect(controller.isZoomed, false);
    });

    test('Text selection toggle', () {
      final controller = FlipPdfController();
      expect(controller.enableTextSelection, true);

      controller.setTextSelectionEnabled(false);
      expect(controller.enableTextSelection, false);

      controller.setTextSelectionEnabled(true);
      expect(controller.enableTextSelection, true);
    });

    test('Navigation handler triggers callback', () async {
      final controller = FlipPdfController();
      controller.updateDocumentReady(pageCount: 10);

      int? targetNavigated;
      bool? wasAnimated;

      controller.attachNavigationHandler((target, {bool animated = true}) async {
        targetNavigated = target;
        wasAnimated = animated;
        controller.updateCurrentPage(target);
      });

      await controller.goToPage(4, animated: true);
      expect(targetNavigated, 4);
      expect(wasAnimated, true);
      expect(controller.currentPage, 4);

      controller.detachNavigationHandler();
    });
  });

  group('TurnJsGeometry tests', () {
    test('TurnJsGeometry forward flip calculation (single page)', () {
      final geom = TurnJsGeometry(
        pageSize: const Size(400, 600),
        progress: 0.35,
        isForward: true,
      );

      expect(geom.isValid, true);
      expect(geom.frontPolygon.length, greaterThanOrEqualTo(3));
      expect(geom.peeledPolygon.length, greaterThanOrEqualTo(3));
      expect(geom.frontClipPath, isNotNull);
      expect(geom.backClipPath, isNotNull);
    });

    test('TurnJsGeometry backward flip calculation (single page)', () {
      final geom = TurnJsGeometry(
        pageSize: const Size(400, 600),
        progress: 0.5,
        isForward: false,
      );

      expect(geom.isValid, true);
      expect(geom.frontPolygon.length, greaterThanOrEqualTo(3));
      expect(geom.peeledPolygon.length, greaterThanOrEqualTo(3));
    });

    test('TurnJsGeometry dual-page spread sweep distance and fold spine bounds', () {
      const pageSize = Size(800, 600); // 2 pages of 400x600, spine at x = 400

      for (final p in [0.1, 0.25, 0.5, 0.75, 0.9]) {
        final geomForward = TurnJsGeometry(
          pageSize: pageSize,
          progress: p,
          isForward: true,
          isDual: true,
        );

        expect(geomForward.isValid, true);
        // Forward turn: dragTarget moves from 800 down towards 0
        expect(geomForward.dragTarget.dx, closeTo(800 - 800 * p, 0.1));
        // Midpoint (fold center) is strictly on the turning right leaf side: >= 400 (spine)
        expect(geomForward.midpoint.dx, greaterThanOrEqualTo(399.0));

        final geomBackward = TurnJsGeometry(
          pageSize: pageSize,
          progress: p,
          isForward: false,
          isDual: true,
        );

        expect(geomBackward.isValid, true);
        // Backward turn: dragTarget moves from 0 up towards 800
        expect(geomBackward.dragTarget.dx, closeTo(800 * p, 0.1));
        // Midpoint (fold center) is strictly on the turning left leaf side: <= 400 (spine)
        expect(geomBackward.midpoint.dx, lessThanOrEqualTo(401.0));
      }
    });

    test('FlipPdfController dual spread navigation step', () async {
      final controller = FlipPdfController();
      controller.updateDocumentReady(pageCount: 10);
      controller.setIsDualPageActive(true);

      expect(controller.isDualPageSpread, true);

      await controller.nextPage(animated: false);
      expect(controller.currentPage, 3); // Stepped by 2 in dual mode

      await controller.nextPage(animated: false);
      expect(controller.currentPage, 5);

      await controller.previousPage(animated: false);
      expect(controller.currentPage, 3);
    });
  });
}

