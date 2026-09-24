# flip_pdf_viewer

A high-performance Flutter PDF viewer featuring a realistic 3D page curl effect, dynamic specular highlights and drop shadows, pinch/double-tap zoom & pan, selectable text with copy-to-clipboard actions, and support for URL, in-memory `Uint8List` data, assets, and files.

## ✨ Features

- 📖 **Realistic 3D Page Curl**: Multi-stage paper physics with moving specular highlights, cylindrical curvature, crease shadows, and lift drop shadows.
- 🔍 **Zoom & Pan**:
  - Pinch-to-zoom on mobile and trackpad.
  - Double-tap to zoom in/out with animated focus.
  - Interactive toolbar zoom controls (`+`, `-`, reset zoom badge).
  - Programmatic zoom via `FlipPdfController` (`zoomIn()`, `zoomOut()`, `setZoomLevel()`, `resetZoom()`).
- 📝 **Selectable Text & Copy**:
  - Drag over text or double-tap words to select.
  - Highlights text bounding boxes.
  - Native-style floating context menu with **Copy** to clipboard.
- 🌐 **URL & Data Sources**: Load PDFs directly from remote URLs (`FlipPdfViewer.network`) or in-memory byte data (`FlipPdfViewer.data`), assets, and files.
- 📱 **Single & Dual Page Spread Modes**: Automatically adapts between single page (portrait) and dual-page open book spread (landscape/tablets).
- 🚀 **Buttery 60fps Performance**: Sliding window LRU texture caching and pre-fetching for instant flip transitions without blank frames or flicker.
- 🕹️ **Intuitive Gestures & Controls**:
  - Horizontal drag / swipe with spring momentum physics.
  - Side margin tap-to-flip.
  - Keyboard arrow keys navigation (PageUp, PageDown, Left, Right, Home, End).
  - Floating top and bottom toolbar overlays with page slider, jump-to-page dialog, zoom controls, and spread toggle.
  - Built-in thumbnail sheet for visual page picking.
- 🎨 **Fully Customizable**: Custom loading, error, and page overlay builders, customizable shadows, curves, and durations.

---

## 📦 Getting Started

Add `flip_pdf_viewer` to your `pubspec.yaml`:

```yaml
dependencies:
  flip_pdf_viewer:
    path: /path/to/flip_pdf_viewer # or pub package
```

---

## 🚀 Quick Usage

### 1. Load from Remote URL with Zoom and Text Selection

```dart
import 'package:flutter/material.dart';
import 'package:flip_pdf_viewer/flip_pdf_viewer.dart';

class NetworkPdfPage extends StatelessWidget {
  const NetworkPdfPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Network PDF Viewer')),
      body: FlipPdfViewer.network(
        'https://example.com/sample.pdf',
        title: 'Sample Document',
        enableZoom: true,
        enableTextSelection: true,
        onTextSelected: (text) => print('Selected: $text'),
        showControls: true,
        enableTapToFlip: true,
        enableSwipeToFlip: true,
      ),
    );
  }
}
```

### 2. Load from In-Memory Data (`Uint8List`)

```dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flip_pdf_viewer/flip_pdf_viewer.dart';

class DataPdfPage extends StatelessWidget {
  const DataPdfPage({super.key, required this.pdfBytes});

  final Uint8List pdfBytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Memory PDF Viewer')),
      body: FlipPdfViewer.data(
        pdfBytes,
        title: 'Document from Bytes',
        enableZoom: true,
        enableTextSelection: true,
      ),
    );
  }
}
```

### 3. Programmatic Navigation & Zoom with `FlipPdfController`

```dart
final controller = FlipPdfController();

// Navigate programmatically
controller.nextPage();
controller.previousPage();
controller.goToPage(12);
controller.firstPage();
controller.lastPage();

// Zoom programmatically
controller.zoomIn();
controller.zoomOut();
controller.setZoomLevel(2.5);
controller.resetZoom();

// Toggle spread mode
controller.setSpreadMode(SpreadMode.dual); // or SpreadMode.single, SpreadMode.auto

// Attach to viewer
FlipPdfViewer.network(
  'https://example.com/sample.pdf',
  controller: controller,
  onPageChanged: (page) => print('Now on page $page'),
);
```

---

## ⚙️ Properties & Customization

| Property | Type | Default | Description |
|---|---|---|---|
| `source` | `PdfSource` | Required | The PDF source (`network`, `data`, `asset`, `file`). |
| `controller` | `FlipPdfController?` | `null` | External controller for navigation, zoom, and spread state. |
| `spreadMode` | `SpreadMode` | `SpreadMode.auto` | Page spread mode (`auto`, `single`, `dual`). |
| `enableZoom` | `bool` | `true` | Enables pinch, double-tap, and toolbar zoom & pan. |
| `minZoom` | `double` | `1.0` | Minimum allowed zoom level. |
| `maxZoom` | `double` | `4.0` | Maximum allowed zoom level. |
| `enableTextSelection`| `bool` | `true` | Enables selecting text and floating copy menu. |
| `textSelectionColor` | `Color` | `Color(0x662196F3)` | Highlight color for selected text. |
| `onTextSelected` | `ValueChanged<String?>?` | `null` | Callback fired when text selection changes. |
| `animationDuration`| `Duration` | `450ms` | Duration of page turn animations. |
| `animationCurve` | `Curve` | `Curves.easeInOutCubic` | Curve for page turn animations. |
| `showSpineShadow` | `bool` | `true` | Renders a center spine gradient in dual mode. |
| `showPageShadow` | `bool` | `true` | Renders dynamic lighting shadow across turning pages. |
| `backgroundColor` | `Color` | `#181818` | Viewer canvas background color. |
| `pageBackgroundColor`| `Color` | `Colors.white` | Background color of raw pages. |
| `enableTapToFlip` | `bool` | `true` | Enables tapping left/right margins to turn pages. |
| `enableSwipeToFlip` | `bool` | `true` | Enables dragging/swiping pages horizontally. |
| `enableKeyboardNavigation`| `bool` | `true` | Enables keyboard arrow/PageUp/PageDown keys. |
| `showControls` | `bool` | `true` | Displays top/bottom toolbars, slider, and zoom buttons. |
| `pageOverlayBuilder` | `Function?` | `null` | Custom builder to overlay widgets over pages. |
| `loadingBuilder` | `Function?` | `null` | Custom widget to display during loading. |
| `errorBuilder` | `Function?` | `null` | Custom widget to display on load error. |

---

## 📄 License

MIT License.
