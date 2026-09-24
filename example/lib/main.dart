import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flip_pdf_viewer/flip_pdf_viewer.dart';
import 'package:http/http.dart' as http;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FlipPdfExampleApp());
}

class FlipPdfExampleApp extends StatelessWidget {
  const FlipPdfExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flip PDF Viewer Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF141414),
        colorScheme: const ColorScheme.dark(
          primary: Colors.blueAccent,
          surface: Color(0xFF1E1E1E),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _urlController = TextEditingController(
    text: /* 'https://www.examplefile.com/file-download/330' */'https://cdn.zeelearn.com/pmcontent/Print/SeniorKG/SrKG_template_Cul1_v1.pdf' /* 'https://raw.githubusercontent.com/mozilla/pdf.js/master/test/pdfs/tracemonkey.pdf' */,
  );

  bool _isLoadingData = false;

  void _openPdfFromUrl() {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfViewerScreen(
          title: 'Remote PDF (URL)',
          source: PdfSource.network(url),
        ),
      ),
    );
  }

  Future<void> _openPdfFromData() async {
    setState(() => _isLoadingData = true);
    try {
      final url = _urlController.text.trim();
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept': 'application/pdf,*/*',
        },
      ).timeout(const Duration(minutes: 5));
      if (response.statusCode == 200 && mounted) {
        final Uint8List bytes = response.bodyBytes;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PdfViewerScreen(
              title: 'Memory PDF (Uint8List Data)',
              source: PdfSource.data(bytes, sourceName: 'downloaded.pdf'),
            ),
          ),
        );
      } else {
        _showError('Failed to fetch bytes: HTTP ${response.statusCode}');
      }
    } catch (e) {
      _showError('Error loading PDF bytes: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingData = false);
      }
    }
  }


  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flip PDF Viewer'),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  size: 72,
                  color: Colors.blueAccent,
                ),
                const SizedBox(height: 16),
                const Text(
                  '3D Page Flip PDF Viewer',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Real paper curl physics, interactive zoom & pan, and selectable text with copy actions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 24),
                // Feature chips
                const Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      avatar: Icon(Icons.auto_stories, size: 16),
                      label: Text('Realistic 3D Curl'),
                    ),
                    Chip(
                      avatar: Icon(Icons.zoom_in, size: 16),
                      label: Text('Pinch & Double-tap Zoom'),
                    ),
                    Chip(
                      avatar: Icon(Icons.text_format, size: 16),
                      label: Text('Text Selection & Copy'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    labelText: 'PDF Document URL',
                    prefixIcon: const Icon(Icons.link),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _isLoadingData ? null : _openPdfFromUrl,
                  icon: const Icon(Icons.cloud_download_rounded),
                  label: const Text(
                    'Load from URL (FlipPdfViewer.network)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _isLoadingData ? null : _openPdfFromData,
                  icon: _isLoadingData
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.memory_rounded),
                  label: const Text(
                    'Load from Data Bytes (FlipPdfViewer.data)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.title,
    required this.source,
  });

  final String title;
  final PdfSource source;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late final FlipPdfController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FlipPdfController(initialSpreadMode: SpreadMode.single);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final pageInfo = _controller.pageCount > 0
                ? ' (${_controller.currentPage}/${_controller.pageCount})'
                : '';
            return Text(
              '${widget.title}$pageInfo',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            );
          },
        ),
        actions: [
          // Text Selection Toggle Button
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final isEnabled = _controller.enableTextSelection;
              return IconButton(
                tooltip: isEnabled ? 'Disable Text Selection' : 'Enable Text Selection',
                icon: Icon(
                  Icons.text_format_rounded,
                  color: isEnabled ? Colors.blueAccent : Colors.white54,
                ),
                onPressed: () {
                  final newState = !isEnabled;
                  _controller.setTextSelectionEnabled(newState);
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 1),
                      content: Text(
                        newState
                            ? 'Text selection enabled (click/long-press & drag text to select)'
                            : 'Text selection disabled',
                      ),
                    ),
                  );
                },
              );
            },
          ),

          // Thumbnail Viewer Drawer / Picker Button
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              return IconButton(
                tooltip: 'Page Thumbnails',
                icon: const Icon(Icons.grid_view_rounded, color: Colors.white),
                onPressed: _controller.isReady
                    ? () => _controller.showThumbnails(context)
                    : null,
              );
            },
          ),

          // Spread Mode Toggle (Single vs Dual Page)
          // ListenableBuilder(
          //   listenable: _controller,
          //   builder: (context, _) {
          //     final isDual = _controller.spreadMode == SpreadMode.dual;
          //     return IconButton(
          //       tooltip: isDual ? 'Switch to Single Page' : 'Switch to Dual Page Spread',
          //       icon: Icon(
          //         isDual ? Icons.menu_book_rounded : Icons.auto_stories_rounded,
          //         color: Colors.white,
          //       ),
          //       onPressed: () {
          //         _controller.setSpreadMode(
          //           isDual ? SpreadMode.single : SpreadMode.dual,
          //         );
          //       },
          //     );
          //   },
          // ),
          const SizedBox(width: 8),
        ],
      ),
      body: FlipPdfViewer(
        source: widget.source,
        controller: _controller,
        showControls: true,
        spreadMode: SpreadMode.single,
        animationDuration: const Duration(milliseconds: 450),
        animationCurve: Curves.easeInOutCubic,
        showSpineShadow: true,
        showPageShadow: true,
        enableZoom: true,
        enableTextSelection: false,
        backgroundColor: const Color(0xFF161616),
        pageBackgroundColor: Colors.white,
        enableTapToFlip: true,
        enableSwipeToFlip: true,
        enableKeyboardNavigation: true,
        onPageChanged: (page) {
          debugPrint('Active PDF page changed to: $page');
        },
        onTextSelected: (text) {
          if (text != null && text.isNotEmpty) {
            debugPrint('User selected text: $text');
          }
        },
      ),
    );
  }
}

