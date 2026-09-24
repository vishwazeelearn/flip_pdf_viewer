## 0.0.1

* Initial release of `flip_pdf_viewer`.
* Added `FlipPdfViewer.network`, `FlipPdfViewer.data`, `FlipPdfViewer.asset`, and `FlipPdfViewer.file` constructors.
* Added interactive 3D page flip effect with realistic perspective transforms and spine/crease shading.
* Added support for both single-page mode and dual-page open book spread mode.
* Added `FlipPdfController` for navigation (`nextPage`, `previousPage`, `goToPage`, `firstPage`, `lastPage`).
* Added sliding window LRU texture caching for smooth 60fps rendering.
* Added built-in navigation controls overlay, page slider, jump dialog, and thumbnail picker.
