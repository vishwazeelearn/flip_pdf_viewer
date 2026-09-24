/// A high-performance Flutter PDF viewer with realistic 3D page flip effects.
///
/// Supports loading PDFs from:
/// - Remote URLs: [FlipPdfViewer.network]
/// - Raw byte data ([Uint8List]): [FlipPdfViewer.data]
/// - Assets: [FlipPdfViewer.asset]
/// - Local files: [FlipPdfViewer.file]
library flip_pdf_viewer;

export 'src/curl/page_curl_painter.dart';
export 'src/curl/turn_js_geometry.dart';
export 'src/curl/turn_js_page_curl_widget.dart';
export 'src/flip_pdf_controller.dart';
export 'src/flip_pdf_viewer.dart';
export 'src/page_flip_widget.dart';
export 'src/pdf_page_cache.dart';
export 'src/pdf_source.dart';
export 'src/text_selection/pdf_text_layer.dart';
export 'src/widgets/pdf_controls_overlay.dart';
export 'src/widgets/thumbnail_drawer.dart';

