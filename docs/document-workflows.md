# Unified Document Workflows (Print, Preview, Export & Import)

The project provides a unified, reusable workflow architecture for any feature package (`feature_*`) that needs **file import** or **report preview, printing, sharing, and exporting**. Feature packages only declare their schema, data source, and styling options—without duplicating any UI code.

---

## 1. Architecture Overview

```text
packages/document_engine   --> Contracts & Engine (UnifiedPrintConfig, UnifiedImportConfig, PdfReportOptions, PdfReportRenderer, StreamingImportPipeline)
packages/shared_ui         --> Unified UI Screens (UnifiedReportPreviewScreen, UnifiedImportScreen, UnifiedPrintHelper, UnifiedImportHelper)
packages/features/<name>   --> Feature Configuration Only (Columns, ReportDefinition, ImportDefinition, Dataset/Commit Callbacks)
```

---

## 2. Unified Print, Preview, Share & Export Guide

### Step 1: Configure `UnifiedPrintConfig`

Each feature specifies:
- **Title & Filename**: `title` and `fileNamePrefix` (automatically sanitized via `safeFileNamePrefix`).
- **Data Source**: either `dataset` for small datasets, or `datasetBuilder` (recommended) to build large `DocumentDataset`s inside `Isolate.run`.
- **Report Structure**: `ReportDefinition` (columns, groupings, summaries, `textDirection` RTL/LTR).
- **Layout & Typography (`PdfReportOptions`)**:
  - `layoutStyle`: `ReportLayoutStyle.standardTable` | `compactTable` | `detailedCards`
  - `pageSize`: `PdfPageSize.a4` | `a5` | `letter`
  - `orientation`: `PdfOrientation.portrait` | `landscape`
  - `titleFontSize`, `subtitleFontSize`, `headerFontSize`, `bodyFontSize`, `footerFontSize`
  - `baseFont`, `boldFont` (optional; defaults to bundled offline `DejaVuSans` fonts with Arabic/Unicode shaping)
  - `stripedRows`, `showGridLines`, `cellPadding`, `primaryColor`
  - `maxPages` (default `500`), `tableChunkSize` (default `50`)
- **Screen Behavior**:
  - `maxPreviewRows` (default `150` to keep Android bitmap rasterization memory-safe; printing, sharing, and exporting always include 100% of rows).
  - `exportFormats`: e.g., `['pdf', 'xlsx', 'csv', 'json']`.
  - `enableThermalPrint`, `thermalPaperWidth`, `onThermalPrintBytes` for ESC/POS thermal receipt printing.

### Complete Integration Example

```dart
import 'dart:isolate';

import 'package:document_engine/document_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_ui/shared_ui.dart';

Future<void> openMyFeaturePrint(
  BuildContext context,
  List<MyItem> items,
) async {
  if (items.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No items available to print.')),
    );
    return;
  }

  final isRtl = Directionality.of(context) == TextDirection.rtl;
  final snapshot = List<MyItem>.unmodifiable(items);
  final columns = <DocumentColumn>[
    DocumentColumn.text(id: 'name', label: 'Name'),
    DocumentColumn.decimal(id: 'amount', label: 'Amount'),
  ];

  final config = UnifiedPrintConfig(
    title: 'Sales Report',
    fileNamePrefix: 'sales_report',
    datasetBuilder: (_) => kIsWeb
        ? Future.value(_buildDataset(snapshot, columns))
        : Isolate.run(() => _buildDataset(snapshot, columns)),
    reportDefinition: ReportDefinition(
      id: 'sales_report',
      title: 'Sales Report',
      columns: columns,
      textDirection: isRtl
          ? DocumentTextDirection.rtl
          : DocumentTextDirection.ltr,
    ),
    pdfOptions: const PdfReportOptions(
      layoutStyle: ReportLayoutStyle.standardTable,
      pageSize: PdfPageSize.a4,
      stripedRows: true,
      bodyFontSize: 9,
    ),
  );

  await UnifiedPrintHelper.openPreview(context, config: config);
}
```

---

## 3. Unified Import Workflow Guide

`UnifiedImportScreen` provides a full-screen import experience matching `UnifiedReportPreviewScreen`:
- Interactive 3-step indicator (`1. Choose File` → `2. Review` → `3. Complete`).
- Built-in preparation guide featuring a mini **Excel-style preview table** (`A, B, C...` column letters, Row 1 headers with `*` for required fields, Row 2 sample values, and one-tap **Copy headers**).
- Streaming import (`StreamingImportPipeline`) for large `CSV` and `JSON` files via `filePath` without loading entire files into RAM.
- Duplicate resolution policy selector (`skip`, `update`, `create`), validation preview, cancellation, and completion summary.

### Complete Integration Example

```dart
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:shared_ui/shared_ui.dart';

Future<void> openMyFeatureImport(BuildContext context) {
  final definition = ImportDefinition(
    targetDefinition: DocumentDefinition(
      id: 'my_items_import',
      title: 'Import Items',
      columns: [
        DocumentColumn.text(
          id: 'name',
          label: 'Name',
          isRequired: true,
          description: 'Required item name',
        ),
        DocumentColumn.text(
          id: 'notes',
          label: 'Notes',
          description: 'Optional description',
        ),
      ],
    ),
  );

  return UnifiedImportHelper.openImport(
    context,
    config: UnifiedImportConfig(
      title: 'Import Items',
      importDefinition: definition,
      onImportCompleted: () {
        // Reload feature list after commit
      },
      onCommitImport: ({
        required bytes,
        required filePath,
        required format,
        required duplicatePolicy,
        required cancellationToken,
        required onProgress,
      }) async {
        // Execute StreamingImportPipeline (for filePath) or in-memory use case (for bytes)
        // and return ImportResultReport
        throw UnimplementedError();
      },
    ),
  );
}
```

---

## 4. Usage & Coding Rules

1. **No Duplicated Print or Import UIs**:
   - Feature packages (`packages/features/*`) must never implement custom print preview screens or custom import modal sheets. Always use `UnifiedPrintHelper.openPreview` and `UnifiedImportHelper.openImport` from `shared_ui`.
2. **Hide Shell Bottom Navigation on Subpages**:
   - Open secondary screens on the root navigator (`Navigator.of(context, rootNavigator: true)`) or set `$parentNavigatorKey = rootNavigatorKey` on nested `GoRouteData` routes in `lib/app/router.dart`.
3. **Never Block the Main UI Isolate**:
   - Build large `DocumentDataset`s via `datasetBuilder` + `Isolate.run` instead of synchronously before pushing the screen.
   - Use `StreamingImportPipeline` for `csv` and `json` files when `filePath` is available.
4. **Prevent Android OOM (`OutOfMemoryError`)**:
   - Keep `maxPreviewRows` bounded (default `150`) and `PdfPreview(dpi: 96)` so `PrintingHandler.onPageRasterized` does not exhaust Android's Dalvik heap.
5. **Support Cancellation, Empty States & Errors**:
   - Forward `CancellationToken` and `DocumentProgressCallback` into `PdfReportRenderer.render` and `onCommitImport`.
   - Handle empty datasets and async failures gracefully (handled automatically by `UnifiedReportPreviewScreen` when using `datasetBuilder`).
6. **Sanitize File Names**:
   - Always use `UnifiedPrintConfig.safeFileNamePrefix` when saving or sharing generated files.
