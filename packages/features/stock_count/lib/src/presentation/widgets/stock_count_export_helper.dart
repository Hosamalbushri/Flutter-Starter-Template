import 'dart:isolate';

import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_merge_compare.dart';

/// Builds tabular datasets, PDF/CSV/Excel exports, and thermal ESC/POS receipts
/// for a stock count session.
abstract final class StockCountExportHelper {
  static DocumentDataset buildDataset({
    required StockCountSession session,
    required List<StockCountItem> items,
    required String skuLabel,
    required String barcodeLabel,
    required String nameLabel,
    required String expectedLabel,
    required String countedLabel,
    required String varianceLabel,
  }) {
    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'sku', label: skuLabel),
      DocumentColumn.text(id: 'barcode', label: barcodeLabel),
      DocumentColumn.text(id: 'name', label: nameLabel),
      DocumentColumn.text(id: 'expected', label: expectedLabel),
      DocumentColumn.text(id: 'counted', label: countedLabel),
      DocumentColumn.text(id: 'variance', label: varianceLabel),
    ];

    final definition = DocumentDefinition(
      id: 'stock_count_report',
      title: '${session.title} (${session.warehouseName})',
      columns: columns,
    );

    final rows = [
      for (var i = 0; i < items.length; i++)
        DocumentRow(
          index: i,
          cells: <String, DocumentValue>{
            'sku': TextDocumentValue(items[i].sku),
            'barcode': TextDocumentValue(items[i].barcode),
            'name': TextDocumentValue(items[i].name),
            'expected': TextDocumentValue(
              items[i].expectedBreakdown.formatCompact(),
            ),
            'counted': TextDocumentValue(
              items[i].countedBreakdown.formatCompact(),
            ),
            'variance': TextDocumentValue(
              items[i].varianceBreakdown.formatCompact(),
            ),
          },
        ),
    ];

    return DocumentDataset(definition: definition, rows: rows);
  }

  /// Opens the unified preview, print (including ESC/POS thermal), share, and
  /// PDF/CSV/Excel export screen via `UnifiedPrintHelper`.
  static Future<void> openPreview(
    BuildContext context, {
    required StockCountSession session,
    required List<StockCountItem> items,
  }) async {
    final l10n = context.l10n;
    if (items.isEmpty) {
      AppSnackbar.show(
        context,
        message: l10n.stockCountEmptyItems,
        variant: AppSnackbarVariant.warning,
      );
      return;
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final skuLabel = l10n.stockCountItemSku;
    final barcodeLabel = l10n.stockCountItemBarcode;
    final nameLabel = l10n.stockCountItemName;
    final expectedLabel = l10n.stockCountExpectedQty;
    final countedLabel = l10n.stockCountCountedQty;
    final varianceLabel = l10n.stockCountVariance;
    final snapshot = List<StockCountItem>.unmodifiable(items);

    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'sku', label: skuLabel),
      DocumentColumn.text(id: 'barcode', label: barcodeLabel),
      DocumentColumn.text(id: 'name', label: nameLabel),
      DocumentColumn.text(id: 'expected', label: expectedLabel),
      DocumentColumn.text(id: 'counted', label: countedLabel),
      DocumentColumn.text(id: 'variance', label: varianceLabel),
    ];

    final config = UnifiedPrintConfig(
      title: session.title,
      fileNamePrefix: 'stock_count_${session.id.substring(0, 8)}',
      datasetBuilder: (_) => kIsWeb
          ? Future.value(
              buildDataset(
                session: session,
                items: snapshot,
                skuLabel: skuLabel,
                barcodeLabel: barcodeLabel,
                nameLabel: nameLabel,
                expectedLabel: expectedLabel,
                countedLabel: countedLabel,
                varianceLabel: varianceLabel,
              ),
            )
          : Isolate.run(
              () => buildDataset(
                session: session,
                items: snapshot,
                skuLabel: skuLabel,
                barcodeLabel: barcodeLabel,
                nameLabel: nameLabel,
                expectedLabel: expectedLabel,
                countedLabel: countedLabel,
                varianceLabel: varianceLabel,
              ),
            ),
      emptyMessage: l10n.stockCountEmptyItems,
      reportDefinition: ReportDefinition(
        id: 'stock_count_report',
        title: '${session.title} — ${session.warehouseName}',
        columns: columns,
        textDirection: isRtl
            ? DocumentTextDirection.rtl
            : DocumentTextDirection.ltr,
      ),
      pdfOptions: const PdfReportOptions(stripedRows: true),
    );

    await UnifiedPrintHelper.openPreview(context, config: config);
  }

  /// Generates raw ESC/POS thermal receipt bytes for direct thermal printers.
  static Uint8List buildThermalReceiptBytes({
    required StockCountSession session,
    required List<StockCountItem> items,
  }) {
    final builder = ThermalReceiptBuilder(paperWidth: ThermalPaperWidth.mm80)
      ..text(
        session.title,
        align: ThermalAlign.center,
        bold: true,
        size: ThermalTextSize.doubleHeight,
      )
      ..text(session.warehouseName, align: ThermalAlign.center)
      ..divider()
      ..text('Total Items: ${items.length}')
      ..text('Matched: ${session.matchedItems}')
      ..text('Discrepancies: ${session.discrepancyItems}')
      ..divider();

    for (final item in items) {
      builder.text(
        '${item.name} | Exp:${item.expectedBreakdown.formatCompact()} '
        'Cnt:${item.countedBreakdown.formatCompact()} '
        'Var:${item.varianceBreakdown.formatCompact()}',
      );
    }

    builder
      ..divider()
      ..feed(2)
      ..cut();

    return builder.toBytes();
  }

  /// Opens print/PDF/Excel/CSV preview for a side-by-side comparison report.
  static Future<void> openComparisonPreview(
    BuildContext context, {
    required StockComparisonReport report,
  }) async {
    final l10n = context.l10n;
    if (report.rows.isEmpty) {
      AppSnackbar.show(
        context,
        message: l10n.stockCountEmptyItems,
        variant: AppSnackbarVariant.warning,
      );
      return;
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'sku', label: l10n.stockCountItemSku),
      DocumentColumn.text(id: 'name', label: l10n.stockCountItemName),
      DocumentColumn.text(id: 'expected', label: l10n.stockCountExpectedQty),
      DocumentColumn.text(id: 'counterA', label: l10n.stockCountCounterA),
      DocumentColumn.text(id: 'counterB', label: l10n.stockCountCounterB),
      DocumentColumn.text(id: 'diff', label: l10n.stockCountDiffLabel),
    ];

    final definition = DocumentDefinition(
      id: 'stock_count_comparison',
      title:
          '${l10n.stockCountComparisonTitle}: ${report.sessionA.title} vs ${report.sessionB.title}',
      columns: columns,
    );

    final rows = [
      for (var i = 0; i < report.rows.length; i++)
        DocumentRow(
          index: i,
          cells: <String, DocumentValue>{
            'sku': TextDocumentValue(report.rows[i].sku),
            'name': TextDocumentValue(report.rows[i].name),
            'expected': TextDocumentValue(
              report.rows[i].expectedBreakdown.formatCompact(),
            ),
            'counterA': TextDocumentValue(
              report.rows[i].itemA?.isCounted == true
                  ? report.rows[i].itemA!.countedBreakdown.formatCompact()
                  : '-',
            ),
            'counterB': TextDocumentValue(
              report.rows[i].itemB?.isCounted == true
                  ? report.rows[i].itemB!.countedBreakdown.formatCompact()
                  : '-',
            ),
            'diff': TextDocumentValue(
              report.rows[i].diffBreakdown.formatCompact(),
            ),
          },
        ),
    ];

    final dataset = DocumentDataset(definition: definition, rows: rows);
    final config = UnifiedPrintConfig(
      title: l10n.stockCountComparisonTitle,
      fileNamePrefix: 'stock_comparison',
      datasetBuilder: (_) => Future.value(dataset),
      emptyMessage: l10n.stockCountEmptyItems,
      reportDefinition: ReportDefinition(
        id: 'stock_count_comparison',
        title: '${report.sessionA.title} vs ${report.sessionB.title}',
        columns: columns,
        textDirection: isRtl
            ? DocumentTextDirection.rtl
            : DocumentTextDirection.ltr,
      ),
      pdfOptions: const PdfReportOptions(stripedRows: true),
    );

    await UnifiedPrintHelper.openPreview(context, config: config);
  }
}
