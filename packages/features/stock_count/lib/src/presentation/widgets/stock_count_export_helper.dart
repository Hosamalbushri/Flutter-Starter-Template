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
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../domain/repositories/stock_count_repository.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';

/// Builds tabular datasets, PDF/CSV/Excel exports, and thermal ESC/POS receipts
/// for a stock count session.
abstract final class StockCountExportHelper {
  /// Returns the localized statement title for [filter] and [session].
  static String statementTitleForFilter(
    StockCountFilter filter, {
    required StockCountSession session,
    required bool isRtl,
  }) {
    final prefix = switch (filter) {
      StockCountFilter.all =>
        isRtl ? 'كشف الجرد الشامل' : 'Full Stock Count Statement',
      StockCountFilter.matched =>
        isRtl ? 'كشف المطابقة' : 'Matched Items Statement',
      StockCountFilter.surplus => isRtl ? 'كشف الزيادة' : 'Surplus Statement',
      StockCountFilter.shortage => isRtl ? 'كشف العجز' : 'Shortage Statement',
      StockCountFilter.variance =>
        isRtl ? 'كشف الفروقات' : 'Variance Statement',
      StockCountFilter.counted =>
        isRtl ? 'كشف الأصناف المجرودة' : 'Counted Items Statement',
      StockCountFilter.uncounted =>
        isRtl ? 'كشف الأصناف غير المجرودة' : 'Uncounted Items Statement',
      StockCountFilter.zeroExpected =>
        isRtl
            ? 'كشف الأصناف ذات الرصيد الصفري'
            : 'Zero Balance Items Statement',
      StockCountFilter.negativeExpected =>
        isRtl
            ? 'كشف الأصناف ذات الرصيد السالب'
            : 'Negative Balance Items Statement',
    };
    return '$prefix — ${session.title} (${session.warehouseName})';
  }

  /// Formats a [StockQuantityBreakdown] using explicit tier names & factors
  /// (e.g. `8 رئيسية · 4 فرعية (×12)`) instead of `8 / 4 / 0`.
  static String formatItemBreakdown(
    StockCountItem item,
    StockQuantityBreakdown breakdown, {
    required bool isRtl,
  }) {
    final mainName = isRtl ? 'رئيسية' : 'Main';
    final subName = isRtl ? 'فرعية' : 'Sub';
    final analyticalName = isRtl ? 'تحليلية' : 'Analyt.';

    final parts = <String>[];
    if (breakdown.main != 0 ||
        (breakdown.sub == 0 && breakdown.analytical == 0)) {
      parts.add('${breakdown.main} $mainName');
    }
    if (breakdown.sub != 0) {
      final factor = item.subUnitFactor > 1 ? ' (×${item.subUnitFactor})' : '';
      parts.add('${breakdown.sub} $subName$factor');
    }
    if (breakdown.analytical != 0) {
      final factor = item.analyticalUnitFactor > 1
          ? ' (×${item.analyticalUnitFactor})'
          : '';
      parts.add('${breakdown.analytical} $analyticalName$factor');
    }
    return parts.join(' · ');
  }

  /// Formats an item's variance with sign and explicit tier names,
  /// avoiding `0 / 0 / 0`.
  static String formatItemVariance(
    StockCountItem item, {
    required bool isRtl,
    required String matchedLabel,
    required String uncountedLabel,
  }) {
    if (!item.isCounted) return uncountedLabel;
    if (item.varianceTotalUnits == 0) return matchedLabel;
    return _formatSignedBreakdown(item.varianceBreakdown, isRtl: isRtl);
  }

  static String _formatPlainBreakdown(
    StockQuantityBreakdown breakdown, {
    required bool isRtl,
  }) {
    final mainName = isRtl ? 'رئيسية' : 'Main';
    final subName = isRtl ? 'فرعية' : 'Sub';
    final analyticalName = isRtl ? 'تحليلية' : 'Analyt.';

    final parts = <String>[];
    if (breakdown.main != 0 ||
        (breakdown.sub == 0 && breakdown.analytical == 0)) {
      parts.add('${breakdown.main} $mainName');
    }
    if (breakdown.sub != 0) {
      parts.add('${breakdown.sub} $subName');
    }
    if (breakdown.analytical != 0) {
      parts.add('${breakdown.analytical} $analyticalName');
    }
    return parts.join(' · ');
  }

  static String _formatSignedBreakdown(
    StockQuantityBreakdown breakdown, {
    required bool isRtl,
  }) {
    if (breakdown.main == 0 &&
        breakdown.sub == 0 &&
        breakdown.analytical == 0) {
      return isRtl ? 'مطابق' : 'Matched';
    }
    final mainName = isRtl ? 'رئيسية' : 'Main';
    final subName = isRtl ? 'فرعية' : 'Sub';
    final analyticalName = isRtl ? 'تحليلية' : 'Analyt.';
    final isNegative =
        breakdown.main < 0 || breakdown.sub < 0 || breakdown.analytical < 0;
    final sign = isNegative ? '-' : '+';

    final parts = <String>[];
    if (breakdown.main != 0) parts.add('${breakdown.main.abs()} $mainName');
    if (breakdown.sub != 0) parts.add('${breakdown.sub.abs()} $subName');
    if (breakdown.analytical != 0) {
      parts.add('${breakdown.analytical.abs()} $analyticalName');
    }
    return '$sign${parts.join(' · ')}';
  }

  /// Builds the column list with 3-tier grouped headers (`رئيسي | فرعي | تحليلي`)
  /// under [expectedLabel], [countedLabel], and [varianceLabel].
  static List<DocumentColumn> buildColumns({
    required String skuLabel,
    required String barcodeLabel,
    required String nameLabel,
    required String expectedLabel,
    required String countedLabel,
    required String varianceLabel,
    required bool isRtl,
    bool isBlindMode = false,
  }) {
    final mainLabel = isRtl ? 'رئيسي' : 'Main';
    final subLabel = isRtl ? 'فرعي' : 'Sub';
    final analyticalLabel = isRtl ? 'تحليلي' : 'Analyt.';

    return <DocumentColumn>[
      DocumentColumn.text(id: 'sku', label: skuLabel),
      DocumentColumn.text(id: 'barcode', label: barcodeLabel),
      DocumentColumn.text(id: 'name', label: nameLabel),
      if (!isBlindMode) ...[
        DocumentColumn.integer(
          id: 'expected_main',
          label: mainLabel,
          groupLabel: expectedLabel,
          alignment: ColumnAlignment.center,
        ),
        DocumentColumn.integer(
          id: 'expected_sub',
          label: subLabel,
          groupLabel: expectedLabel,
          alignment: ColumnAlignment.center,
        ),
        DocumentColumn.integer(
          id: 'expected_analytical',
          label: analyticalLabel,
          groupLabel: expectedLabel,
          alignment: ColumnAlignment.center,
        ),
      ],
      DocumentColumn.integer(
        id: 'counted_main',
        label: mainLabel,
        groupLabel: countedLabel,
        alignment: ColumnAlignment.center,
      ),
      DocumentColumn.integer(
        id: 'counted_sub',
        label: subLabel,
        groupLabel: countedLabel,
        alignment: ColumnAlignment.center,
      ),
      DocumentColumn.integer(
        id: 'counted_analytical',
        label: analyticalLabel,
        groupLabel: countedLabel,
        alignment: ColumnAlignment.center,
      ),
      if (!isBlindMode) ...[
        DocumentColumn.integer(
          id: 'variance_main',
          label: mainLabel,
          groupLabel: varianceLabel,
          alignment: ColumnAlignment.center,
        ),
        DocumentColumn.integer(
          id: 'variance_sub',
          label: subLabel,
          groupLabel: varianceLabel,
          alignment: ColumnAlignment.center,
        ),
        DocumentColumn.integer(
          id: 'variance_analytical',
          label: analyticalLabel,
          groupLabel: varianceLabel,
          alignment: ColumnAlignment.center,
        ),
      ],
    ];
  }

  static DocumentDataset buildDataset({
    required StockCountSession session,
    required List<StockCountItem> items,
    required String skuLabel,
    required String barcodeLabel,
    required String nameLabel,
    required String expectedLabel,
    required String countedLabel,
    required String varianceLabel,
    String? reportTitle,
    bool isRtl = true,
    String matchedLabel = 'مطابق',
    String uncountedLabel = 'غير مجرود',
  }) {
    final isBlindMode = session.isBlindCount;
    final columns = buildColumns(
      skuLabel: skuLabel,
      barcodeLabel: barcodeLabel,
      nameLabel: nameLabel,
      expectedLabel: expectedLabel,
      countedLabel: countedLabel,
      varianceLabel: varianceLabel,
      isRtl: isRtl,
      isBlindMode: isBlindMode,
    );

    final definition = DocumentDefinition(
      id: 'stock_count_report',
      title: reportTitle ?? '${session.title} (${session.warehouseName})',
      columns: columns,
    );

    final rows = [
      for (var i = 0; i < items.length; i++)
        () {
          final item = items[i];
          final exp = item.expectedBreakdown;
          final cnt = item.countedBreakdown;
          final varB = item.varianceBreakdown;
          return DocumentRow(
            index: i,
            cells: <String, DocumentValue>{
              'sku': TextDocumentValue(item.sku),
              'barcode': TextDocumentValue(item.barcode),
              'name': TextDocumentValue(item.name),
              if (!isBlindMode) ...{
                'expected_main': IntDocumentValue(exp.main),
                'expected_sub': IntDocumentValue(exp.sub),
                'expected_analytical': IntDocumentValue(exp.analytical),
              },
              'counted_main': item.isCounted
                  ? IntDocumentValue(cnt.main)
                  : const TextDocumentValue('-'),
              'counted_sub': item.isCounted
                  ? IntDocumentValue(cnt.sub)
                  : const TextDocumentValue('-'),
              'counted_analytical': item.isCounted
                  ? IntDocumentValue(cnt.analytical)
                  : const TextDocumentValue('-'),
              if (!isBlindMode) ...{
                'variance_main': item.isCounted
                    ? IntDocumentValue(varB.main)
                    : const TextDocumentValue('-'),
                'variance_sub': item.isCounted
                    ? IntDocumentValue(varB.sub)
                    : const TextDocumentValue('-'),
                'variance_analytical': item.isCounted
                    ? IntDocumentValue(varB.analytical)
                    : const TextDocumentValue('-'),
              },
            },
          );
        }(),
    ];

    return DocumentDataset(definition: definition, rows: rows);
  }

  /// Builds a zero-leakage blind-count package dataset (no book/expected or
  /// variance columns) to send to a warehouse keeper's device.
  static DocumentDataset buildBlindPackageDataset({
    required StockCountSession session,
    required List<StockCountItem> items,
    bool isRtl = true,
  }) {
    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'sku', label: isRtl ? 'رمز الصنف' : 'SKU'),
      DocumentColumn.text(id: 'barcode', label: isRtl ? 'الباركود' : 'Barcode'),
      DocumentColumn.text(id: 'name', label: isRtl ? 'اسم الصنف' : 'Item Name'),
      DocumentColumn.text(id: 'unit', label: isRtl ? 'الوحدة' : 'Unit'),
      DocumentColumn.integer(
        id: 'sub_unit_factor',
        label: isRtl ? 'العبوة الفرعية' : 'Sub Pack Factor',
      ),
      DocumentColumn.integer(
        id: 'analytical_unit_factor',
        label: isRtl ? 'العبوة التحليلية' : 'Analytical Pack Factor',
      ),
    ];
    final definition = DocumentDefinition(
      id: 'stock_count_blind_package',
      title: isRtl
          ? 'حزمة جرد أعمى — ${session.title}'
          : 'Blind Count Package — ${session.title}',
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
            'unit': TextDocumentValue(items[i].unit),
            'sub_unit_factor': IntDocumentValue(items[i].subUnitFactor),
            'analytical_unit_factor': IntDocumentValue(
              items[i].analyticalUnitFactor,
            ),
          },
        ),
    ];
    return DocumentDataset(definition: definition, rows: rows);
  }

  /// Opens the unified preview, print (including ESC/POS thermal), share, and
  /// PDF/CSV/Excel export screen via `UnifiedPrintHelper`.
  /// Opens [UnifiedReportPreviewScreen] immediately and streams only the
  /// items matching [filter] from [repository] in the background so large
  /// sessions open with zero UI stall and show the multi-stage waiting UI.
  static Future<void> openPreviewForSession(
    BuildContext context, {
    required StockCountSession session,
    required StockCountRepository repository,
    StockCountFilter filter = StockCountFilter.all,
  }) async {
    final effectiveFilter =
        session.isBlindCount &&
            filter != StockCountFilter.all &&
            filter != StockCountFilter.counted &&
            filter != StockCountFilter.uncounted
        ? StockCountFilter.all
        : filter;

    final l10n = context.l10n;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final skuLabel = l10n.stockCountItemSku;
    final barcodeLabel = l10n.stockCountItemBarcode;
    final nameLabel = l10n.stockCountItemName;
    final expectedLabel = l10n.stockCountExpectedQty;
    final countedLabel = l10n.stockCountCountedQty;
    final varianceLabel = l10n.stockCountVariance;
    final matchedLabel = l10n.stockCountMatchedLabel;
    final uncountedLabel = l10n.stockCountFilterUncounted;
    final statementTitle = statementTitleForFilter(
      effectiveFilter,
      session: session,
      isRtl: isRtl,
    );
    final columns = buildColumns(
      skuLabel: skuLabel,
      barcodeLabel: barcodeLabel,
      nameLabel: nameLabel,
      expectedLabel: expectedLabel,
      countedLabel: countedLabel,
      varianceLabel: varianceLabel,
      isRtl: isRtl,
      isBlindMode: session.isBlindCount,
    );
    final shortId = session.id.length > 8
        ? session.id.substring(0, 8)
        : session.id;
    final domainFilter = switch (effectiveFilter) {
      StockCountFilter.all => StockItemsFilter.all,
      StockCountFilter.matched => StockItemsFilter.matched,
      StockCountFilter.surplus => StockItemsFilter.surplus,
      StockCountFilter.shortage => StockItemsFilter.shortage,
      StockCountFilter.variance => StockItemsFilter.variance,
      StockCountFilter.counted => StockItemsFilter.counted,
      StockCountFilter.uncounted => StockItemsFilter.uncounted,
      StockCountFilter.zeroExpected => StockItemsFilter.zeroExpected,
      StockCountFilter.negativeExpected => StockItemsFilter.negativeExpected,
    };

    final knownCount = switch (effectiveFilter) {
      StockCountFilter.all => session.totalItems,
      StockCountFilter.matched => session.matchedItems,
      StockCountFilter.surplus => session.surplusItems,
      StockCountFilter.shortage => session.shortageItems,
      StockCountFilter.variance => session.discrepancyItems,
      StockCountFilter.counted => session.countedItems,
      StockCountFilter.uncounted =>
        (session.totalItems - session.countedItems).clamp(
          0,
          session.totalItems,
        ),
      StockCountFilter.zeroExpected => session.zeroExpectedItems,
      StockCountFilter.negativeExpected => session.negativeExpectedItems,
    };

    final dataSource = _StockCountReportDataSource(
      session: session,
      repository: repository,
      domainFilter: domainFilter,
      knownRowCount: knownCount,
      definition: DocumentDefinition(
        id: 'stock_count_${effectiveFilter.name}_report',
        title: statementTitle,
        columns: columns,
      ),
      skuLabel: skuLabel,
      barcodeLabel: barcodeLabel,
      nameLabel: nameLabel,
      expectedLabel: expectedLabel,
      countedLabel: countedLabel,
      varianceLabel: varianceLabel,
      reportTitle: statementTitle,
      isRtl: isRtl,
      matchedLabel: matchedLabel,
      uncountedLabel: uncountedLabel,
    );

    final config = UnifiedPrintConfig(
      title: statementTitle,
      fileNamePrefix: 'stock_count_${effectiveFilter.name}_$shortId',
      maxPreviewRows: 150,
      dataSource: dataSource,
      emptyMessage: l10n.stockCountEmptyItems,
      reportDefinition: ReportDefinition(
        id: 'stock_count_${effectiveFilter.name}_report',
        title: statementTitle,
        columns: columns,
        textDirection: isRtl
            ? DocumentTextDirection.rtl
            : DocumentTextDirection.ltr,
      ),
      pdfOptions: const PdfReportOptions(
        stripedRows: true,
        showGridLines: true,
        tableChunkSize: 1000,
      ),
    );

    await UnifiedPrintHelper.openPreview(context, config: config);
  }

  static Future<DocumentDataset> _buildDatasetAsync({
    required StockCountSession session,
    required List<StockCountItem> items,
    required String skuLabel,
    required String barcodeLabel,
    required String nameLabel,
    required String expectedLabel,
    required String countedLabel,
    required String varianceLabel,
    required String reportTitle,
    required bool isRtl,
    required String matchedLabel,
    required String uncountedLabel,
  }) {
    if (kIsWeb) {
      return Future.value(
        buildDataset(
          session: session,
          items: items,
          skuLabel: skuLabel,
          barcodeLabel: barcodeLabel,
          nameLabel: nameLabel,
          expectedLabel: expectedLabel,
          countedLabel: countedLabel,
          varianceLabel: varianceLabel,
          reportTitle: reportTitle,
          isRtl: isRtl,
          matchedLabel: matchedLabel,
          uncountedLabel: uncountedLabel,
        ),
      );
    }
    return Isolate.run(
      () => buildDataset(
        session: session,
        items: items,
        skuLabel: skuLabel,
        barcodeLabel: barcodeLabel,
        nameLabel: nameLabel,
        expectedLabel: expectedLabel,
        countedLabel: countedLabel,
        varianceLabel: varianceLabel,
        reportTitle: reportTitle,
        isRtl: isRtl,
        matchedLabel: matchedLabel,
        uncountedLabel: uncountedLabel,
      ),
    );
  }

  static Future<void> openPreview(
    BuildContext context, {
    required StockCountSession session,
    required List<StockCountItem> items,
    StockCountFilter filter = StockCountFilter.all,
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
    final matchedLabel = l10n.stockCountMatchedLabel;
    final uncountedLabel = l10n.stockCountFilterUncounted;
    final statementTitle = statementTitleForFilter(
      filter,
      session: session,
      isRtl: isRtl,
    );
    final snapshot = List<StockCountItem>.unmodifiable(items);

    final columns = buildColumns(
      skuLabel: skuLabel,
      barcodeLabel: barcodeLabel,
      nameLabel: nameLabel,
      expectedLabel: expectedLabel,
      countedLabel: countedLabel,
      varianceLabel: varianceLabel,
      isRtl: isRtl,
      isBlindMode: session.isBlindCount,
    );

    final shortId = session.id.length > 8
        ? session.id.substring(0, 8)
        : session.id;
    final config = UnifiedPrintConfig(
      title: statementTitle,
      fileNamePrefix: 'stock_count_${filter.name}_$shortId',
      maxPreviewRows: 150,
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
                reportTitle: statementTitle,
                isRtl: isRtl,
                matchedLabel: matchedLabel,
                uncountedLabel: uncountedLabel,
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
                reportTitle: statementTitle,
                isRtl: isRtl,
                matchedLabel: matchedLabel,
                uncountedLabel: uncountedLabel,
              ),
            ),
      emptyMessage: l10n.stockCountEmptyItems,
      reportDefinition: ReportDefinition(
        id: 'stock_count_${filter.name}_report',
        title: statementTitle,
        columns: columns,
        textDirection: isRtl
            ? DocumentTextDirection.rtl
            : DocumentTextDirection.ltr,
      ),
      pdfOptions: const PdfReportOptions(
        stripedRows: true,
        showGridLines: true,
        tableChunkSize: 1000,
      ),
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
      final exp = formatItemBreakdown(
        item,
        item.expectedBreakdown,
        isRtl: false,
      );
      final cnt = item.isCounted
          ? formatItemBreakdown(item, item.countedBreakdown, isRtl: false)
          : 'Uncounted';
      final variance = formatItemVariance(
        item,
        isRtl: false,
        matchedLabel: 'Matched',
        uncountedLabel: 'Uncounted',
      );
      builder.text('${item.name} | Exp:$exp | Cnt:$cnt | Var:$variance');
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
    final skuLabel = l10n.stockCountItemSku;
    final nameLabel = l10n.stockCountItemName;
    final expectedLabel = l10n.stockCountExpectedQty;
    final counterALabel = l10n.stockCountCounterA;
    final counterBLabel = l10n.stockCountCounterB;
    final diffLabel = l10n.stockCountDiffLabel;
    final comparisonTitle = l10n.stockCountComparisonTitle;
    final rowsSnapshot = List<StockComparisonRow>.unmodifiable(report.rows);
    final sessionATitle = report.sessionA.title;
    final sessionBTitle = report.sessionB.title;

    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'sku', label: skuLabel),
      DocumentColumn.text(id: 'name', label: nameLabel),
      DocumentColumn.text(id: 'expected', label: expectedLabel),
      DocumentColumn.text(id: 'counterA', label: counterALabel),
      DocumentColumn.text(id: 'counterB', label: counterBLabel),
      DocumentColumn.text(id: 'diff', label: diffLabel),
    ];

    DocumentDataset buildComparisonDataset() {
      final definition = DocumentDefinition(
        id: 'stock_count_comparison',
        title: '$comparisonTitle: $sessionATitle vs $sessionBTitle',
        columns: columns,
      );
      final rows = [
        for (var i = 0; i < rowsSnapshot.length; i++)
          DocumentRow(
            index: i,
            cells: <String, DocumentValue>{
              'sku': TextDocumentValue(rowsSnapshot[i].sku),
              'name': TextDocumentValue(rowsSnapshot[i].name),
              'expected': TextDocumentValue(
                _formatPlainBreakdown(
                  rowsSnapshot[i].expectedBreakdown,
                  isRtl: isRtl,
                ),
              ),
              'counterA': TextDocumentValue(
                rowsSnapshot[i].itemA?.isCounted == true
                    ? _formatPlainBreakdown(
                        rowsSnapshot[i].itemA!.countedBreakdown,
                        isRtl: isRtl,
                      )
                    : '-',
              ),
              'counterB': TextDocumentValue(
                rowsSnapshot[i].itemB?.isCounted == true
                    ? _formatPlainBreakdown(
                        rowsSnapshot[i].itemB!.countedBreakdown,
                        isRtl: isRtl,
                      )
                    : '-',
              ),
              'diff': TextDocumentValue(
                _formatSignedBreakdown(
                  rowsSnapshot[i].diffBreakdown,
                  isRtl: isRtl,
                ),
              ),
            },
          ),
      ];
      return DocumentDataset(definition: definition, rows: rows);
    }

    final config = UnifiedPrintConfig(
      title: comparisonTitle,
      fileNamePrefix: 'stock_comparison',
      maxPreviewRows: 150,
      datasetBuilder: (_) => kIsWeb
          ? Future.value(buildComparisonDataset())
          : Isolate.run(buildComparisonDataset),
      emptyMessage: l10n.stockCountEmptyItems,
      reportDefinition: ReportDefinition(
        id: 'stock_count_comparison',
        title: '$sessionATitle vs $sessionBTitle',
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

final class _StockCountReportDataSource implements DocumentDataSource {
  const _StockCountReportDataSource({
    required this.session,
    required this.repository,
    required this.domainFilter,
    required this.knownRowCount,
    required this.definition,
    required this.skuLabel,
    required this.barcodeLabel,
    required this.nameLabel,
    required this.expectedLabel,
    required this.countedLabel,
    required this.varianceLabel,
    required this.reportTitle,
    required this.isRtl,
    required this.matchedLabel,
    required this.uncountedLabel,
  });

  final StockCountSession session;
  final StockCountRepository repository;
  final StockItemsFilter domainFilter;
  final int knownRowCount;
  @override
  final DocumentDefinition definition;
  final String skuLabel;
  final String barcodeLabel;
  final String nameLabel;
  final String expectedLabel;
  final String countedLabel;
  final String varianceLabel;
  final String reportTitle;
  final bool isRtl;
  final String matchedLabel;
  final String uncountedLabel;

  @override
  Future<int?> getRowCount({CancellationToken? cancellationToken}) async {
    cancellationToken?.throwIfCancelled();
    return knownRowCount;
  }

  @override
  Stream<DocumentRow> openStream({
    CancellationToken? cancellationToken,
  }) async* {
    const chunkSize = 2000;
    var offset = 0;
    while (true) {
      cancellationToken?.throwIfCancelled();
      final page = await repository.listItemsPage(
        sessionId: session.id,
        filter: domainFilter,
        positiveExpectedOnly: false,
        offset: offset,
        limit: chunkSize,
      );
      if (page.items.isEmpty) break;
      final chunkDataset = await StockCountExportHelper._buildDatasetAsync(
        session: session,
        items: page.items,
        skuLabel: skuLabel,
        barcodeLabel: barcodeLabel,
        nameLabel: nameLabel,
        expectedLabel: expectedLabel,
        countedLabel: countedLabel,
        varianceLabel: varianceLabel,
        reportTitle: reportTitle,
        isRtl: isRtl,
        matchedLabel: matchedLabel,
        uncountedLabel: uncountedLabel,
      );
      for (final row in chunkDataset.rows) {
        cancellationToken?.throwIfCancelled();
        yield row;
      }
      offset += page.items.length;
      if (!page.hasMore) break;
    }
  }

  @override
  Future<DocumentDataset> toDataset({
    int? limit,
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    cancellationToken?.throwIfCancelled();
    if (limit != null && limit > 0) {
      final page = await repository.listItemsPage(
        sessionId: session.id,
        filter: domainFilter,
        positiveExpectedOnly: false,
        offset: 0,
        limit: limit,
      );
      cancellationToken?.throwIfCancelled();
      return StockCountExportHelper._buildDatasetAsync(
        session: session,
        items: page.items,
        skuLabel: skuLabel,
        barcodeLabel: barcodeLabel,
        nameLabel: nameLabel,
        expectedLabel: expectedLabel,
        countedLabel: countedLabel,
        varianceLabel: varianceLabel,
        reportTitle: reportTitle,
        isRtl: isRtl,
        matchedLabel: matchedLabel,
        uncountedLabel: uncountedLabel,
      );
    }

    final List<StockCountItem> items;
    if (domainFilter == StockItemsFilter.all) {
      items = await repository.listItems(session.id);
    } else {
      const chunkSize = 5000;
      final collected = <StockCountItem>[];
      var offset = 0;
      while (true) {
        cancellationToken?.throwIfCancelled();
        final page = await repository.listItemsPage(
          sessionId: session.id,
          filter: domainFilter,
          positiveExpectedOnly: false,
          offset: offset,
          limit: chunkSize,
        );
        if (page.items.isEmpty) break;
        collected.addAll(page.items);
        offset += page.items.length;
        if (!page.hasMore) break;
      }
      items = collected;
    }
    cancellationToken?.throwIfCancelled();
    return StockCountExportHelper._buildDatasetAsync(
      session: session,
      items: items,
      skuLabel: skuLabel,
      barcodeLabel: barcodeLabel,
      nameLabel: nameLabel,
      expectedLabel: expectedLabel,
      countedLabel: countedLabel,
      varianceLabel: varianceLabel,
      reportTitle: reportTitle,
      isRtl: isRtl,
      matchedLabel: matchedLabel,
      uncountedLabel: uncountedLabel,
    );
  }
}
