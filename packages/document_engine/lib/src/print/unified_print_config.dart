import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../datasource/document_data_source.dart';
import '../model/document_dataset.dart';
import '../pdf/pdf_options.dart';
import '../report/report_definition.dart';
import 'thermal/thermal_models.dart';

/// Unified configuration contract provided by any feature package to open the
/// shared print, preview, and export screen.
@immutable
class UnifiedPrintConfig {
  const UnifiedPrintConfig({
    required this.title,
    required this.fileNamePrefix,
    required this.reportDefinition,
    this.dataset,
    this.datasetBuilder,
    this.dataSource,
    this.dataSourceBuilder,
    this.pdfOptions = const PdfReportOptions(),
    this.exportFormats = const <String>['pdf', 'xlsx', 'csv', 'json'],
    this.allowLayoutCustomization = true,
    this.allowPaperCustomization = true,
    this.allowFontSizeCustomization = true,
    this.enableThermalPrint = false,
    this.thermalPaperWidth = ThermalPaperWidth.mm80,
    this.onThermalPrintBytes,
    this.showQuotaBanner = true,
    this.maxPreviewRows = 150,
    this.emptyMessage,
  }) : assert(
         dataset != null ||
             datasetBuilder != null ||
             dataSource != null ||
             dataSourceBuilder != null,
         'Provide dataset, datasetBuilder, dataSource, or dataSourceBuilder.',
       );

  /// Screen title shown in the unified preview top bar.
  final String title;

  /// Base file name (without extension) used for sharing and exporting.
  final String fileNamePrefix;

  /// Report structure, columns, groupings, summaries, and text direction.
  final ReportDefinition reportDefinition;

  /// Prebuilt dataset to render and export.
  final DocumentDataset? dataset;

  /// Optional async loader for dynamic or large datasets.
  final Future<DocumentDataset> Function(UnifiedPrintConfig config)?
  datasetBuilder;

  /// Optional lazy [DocumentDataSource] for preview-limit-aware & streaming
  /// exports without loading full datasets into memory.
  final DocumentDataSource? dataSource;

  /// Optional factory returning a lazy [DocumentDataSource].
  final DocumentDataSource Function(UnifiedPrintConfig config)?
  dataSourceBuilder;

  bool get hasLazyDataSource => dataSource != null || dataSourceBuilder != null;

  DocumentDataSource? resolveDataSource() =>
      dataSource ?? dataSourceBuilder?.call(this);

  /// Default PDF layout, paper, font, and color options.
  final PdfReportOptions pdfOptions;

  /// Export format IDs enabled in the bottom action bar.
  final List<String> exportFormats;

  /// Whether the user can switch between table, compact, and card layouts.
  final bool allowLayoutCustomization;

  /// Whether the user can change paper size (A4/A5/Letter) and orientation.
  final bool allowPaperCustomization;

  /// Whether the user can adjust body font size from the preview toolbar.
  final bool allowFontSizeCustomization;

  /// Whether to show a thermal receipt printing action in the bottom bar.
  final bool enableThermalPrint;

  /// Paper width used when [enableThermalPrint] is true.
  final ThermalPaperWidth thermalPaperWidth;

  /// Optional transport callback invoked with compiled ESC/POS bytes when
  /// thermal printing is triggered.
  final Future<void> Function(Uint8List bytes)? onThermalPrintBytes;

  /// Whether to show the documents quota banner at the top of the preview.
  final bool showQuotaBanner;

  /// Maximum number of rows rendered in the live `PdfPreview` canvas to keep
  /// mobile memory usage bounded. Print, share, and export always use all rows.
  final int maxPreviewRows;

  /// Optional message shown when the resolved dataset has zero rows.
  final String? emptyMessage;

  /// Sanitized file name prefix safe for Android, iOS, and desktop filesystems.
  String get safeFileNamePrefix {
    final cleaned = fileNamePrefix
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'report' : cleaned;
  }

  /// Resolves the full [DocumentDataset] from [dataset], [datasetBuilder], or
  /// [resolveDataSource].
  Future<DocumentDataset> resolveDataset() async {
    if (datasetBuilder != null) {
      return datasetBuilder!(this);
    }
    if (dataset != null) {
      return dataset!;
    }
    final ds = resolveDataSource();
    if (ds != null) {
      return ds.toDataset();
    }
    throw StateError('UnifiedPrintConfig has no dataset or dataSource.');
  }

  /// Returns a copy with overridden fields.
  UnifiedPrintConfig copyWith({
    String? title,
    String? fileNamePrefix,
    ReportDefinition? reportDefinition,
    DocumentDataset? dataset,
    Future<DocumentDataset> Function(UnifiedPrintConfig config)? datasetBuilder,
    DocumentDataSource? dataSource,
    DocumentDataSource Function(UnifiedPrintConfig config)? dataSourceBuilder,
    PdfReportOptions? pdfOptions,
    List<String>? exportFormats,
    bool? allowLayoutCustomization,
    bool? allowPaperCustomization,
    bool? allowFontSizeCustomization,
    bool? enableThermalPrint,
    ThermalPaperWidth? thermalPaperWidth,
    Future<void> Function(Uint8List bytes)? onThermalPrintBytes,
    bool? showQuotaBanner,
    int? maxPreviewRows,
    String? emptyMessage,
  }) => UnifiedPrintConfig(
    title: title ?? this.title,
    fileNamePrefix: fileNamePrefix ?? this.fileNamePrefix,
    reportDefinition: reportDefinition ?? this.reportDefinition,
    dataset: dataset ?? this.dataset,
    datasetBuilder: datasetBuilder ?? this.datasetBuilder,
    dataSource: dataSource ?? this.dataSource,
    dataSourceBuilder: dataSourceBuilder ?? this.dataSourceBuilder,
    pdfOptions: pdfOptions ?? this.pdfOptions,
    exportFormats: exportFormats ?? this.exportFormats,
    allowLayoutCustomization:
        allowLayoutCustomization ?? this.allowLayoutCustomization,
    allowPaperCustomization:
        allowPaperCustomization ?? this.allowPaperCustomization,
    allowFontSizeCustomization:
        allowFontSizeCustomization ?? this.allowFontSizeCustomization,
    enableThermalPrint: enableThermalPrint ?? this.enableThermalPrint,
    thermalPaperWidth: thermalPaperWidth ?? this.thermalPaperWidth,
    onThermalPrintBytes: onThermalPrintBytes ?? this.onThermalPrintBytes,
    showQuotaBanner: showQuotaBanner ?? this.showQuotaBanner,
    maxPreviewRows: maxPreviewRows ?? this.maxPreviewRows,
    emptyMessage: emptyMessage ?? this.emptyMessage,
  );
}
