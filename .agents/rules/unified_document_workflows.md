---
description: Rules for using the unified print, export, and import workflows in document_engine and shared_ui
---

# Unified Document Workflows (Print, Preview, Export & Import)

When implementing or modifying printing, report preview, export, or file import in any feature package (`packages/features/*`):

1. **Reuse Unified Screens (No Duplicated Feature UI)**:
   - **Never** create bespoke report-preview screens or custom import modal sheets inside feature packages.
   - For printing/preview/export, build a `UnifiedPrintConfig` (`package:document_engine`) and call `UnifiedPrintHelper.openPreview(context, config: ...)` (`package:shared_ui`).
   - For importing CSV/XLSX/JSON files, build a `UnifiedImportConfig` (`package:document_engine`) and call `UnifiedImportHelper.openImport(context, config: ...)` (`package:shared_ui`).

2. **Keep Shell Bottom Navigation Hidden on Subpages**:
   - Push secondary screens on the root navigator (`Navigator.of(context, rootNavigator: true)`) or set `static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;` on nested `GoRouteData` classes in `lib/app/router.dart`.

3. **Never Block the Main UI Isolate**:
   - For large datasets, pass `datasetBuilder` using `Isolate.run(...)` (with a `kIsWeb` fallback) to `UnifiedPrintConfig` instead of building `DocumentDataset` synchronously on the UI thread.
   - Rely on `PdfReportRenderer`'s background `Isolate.run` and `tableChunkSize` chunking; never render thousands of PDF rows synchronously on the UI isolate.
   - For CSV/JSON imports with a filesystem `filePath`, execute `StreamingImportPipeline` instead of reading the full file into memory.

4. **Prevent Android OOM in `PdfPreview`**:
   - Keep `UnifiedPrintConfig.maxPreviewRows` bounded (default `150`) and keep `PdfPreview(dpi: 96)` so `PrintingHandler.onPageRasterized` does not exhaust Android's Dalvik heap; full datasets are rendered on demand only when printing/sharing/exporting.

5. **Safe Filenames & Cancellation**:
   - Always use `UnifiedPrintConfig.safeFileNamePrefix` when naming exported or shared files.
   - Always forward `CancellationToken` and `DocumentProgressCallback` in `onCommitImport` and `PdfReportRenderer.render`.
