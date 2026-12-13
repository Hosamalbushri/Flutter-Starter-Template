import 'dart:isolate';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../model/document_column.dart';
import '../model/document_dataset.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import '../report/evaluated_report.dart';
import '../report/report_definition.dart';
import '../report/report_engine.dart';
import '../report/report_renderer.dart';
import 'bundled_pdf_fonts.dart';
import 'pdf_options.dart';

/// Professional multi-page PDF document renderer supporting headers, footers,
/// repeated column headers, grouping subtotals, grand totals, and Arabic RTL shaping.
class PdfReportRenderer implements ReportRenderer {
  const PdfReportRenderer({
    this.options = const PdfReportOptions(),
    this.engine = const ReportEngine(),
  });

  final PdfReportOptions options;
  final ReportEngine engine;

  @override
  String get formatId => 'pdf';

  @override
  String get primaryExtension => 'pdf';

  @override
  Future<List<int>> render(
    ReportDefinition definition,
    DocumentDataset dataset, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    cancellationToken?.throwIfCancelled();

    final canUseIsolate =
        !const bool.fromEnvironment('dart.library.js_interop') &&
        options.baseFont == null &&
        options.boldFont == null;

    if (canUseIsolate && onProgress == null && definition.filter == null) {
      final bytes = await Isolate.run(
        () => _renderInIsolate(definition, dataset, options, engine),
      );
      cancellationToken?.throwIfCancelled();
      return bytes;
    }

    final evaluated = engine.evaluate(
      definition,
      dataset,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );

    cancellationToken?.throwIfCancelled();

    onProgress?.call(
      const DocumentProgress(
        phase: DocumentPhase.rendering,
        current: 0,
        total: 100,
        message: 'Composing PDF layout...',
      ),
    );

    final List<int> pdfBytes;
    if (canUseIsolate) {
      final sendableDefinition = definition.copyWith(filter: null);
      pdfBytes = await Isolate.run(
        () => _renderEvaluatedInIsolate(sendableDefinition, evaluated, options),
      );
    } else {
      pdfBytes = await _renderEvaluated(definition, evaluated, options);
    }
    cancellationToken?.throwIfCancelled();

    onProgress?.call(
      const DocumentProgress(
        phase: DocumentPhase.writing,
        current: 50,
        total: 100,
        message: 'Writing PDF binary stream...',
      ),
    );

    onProgress?.call(
      const DocumentProgress(
        phase: DocumentPhase.completed,
        current: 100,
        total: 100,
        message: 'PDF generation complete.',
      ),
    );

    return pdfBytes;
  }

  static Future<List<int>> _renderInIsolate(
    ReportDefinition definition,
    DocumentDataset dataset,
    PdfReportOptions options,
    ReportEngine engine,
  ) {
    final evaluated = engine.evaluate(definition, dataset);
    return _renderEvaluated(definition, evaluated, options);
  }

  static Future<List<int>> _renderEvaluatedInIsolate(
    ReportDefinition definition,
    EvaluatedReport evaluated,
    PdfReportOptions options,
  ) {
    return _renderEvaluated(definition, evaluated, options);
  }

  static Future<List<int>> _renderEvaluated(
    ReportDefinition definition,
    EvaluatedReport evaluated,
    PdfReportOptions options,
  ) async {
    final renderer = PdfReportRenderer(options: options);
    final doc = pw.Document(
      title: definition.title,
      author: definition.metadata.author,
      subject: definition.subtitle,
      theme: pw.ThemeData.withFont(
        base: options.baseFont ?? BundledPdfFonts.regular,
        bold: options.boldFont ?? BundledPdfFonts.bold,
      ),
    );

    final pageFormat = options.resolvePageFormat();
    final textDirection = definition.isRtl
        ? pw.TextDirection.rtl
        : pw.TextDirection.ltr;

    doc.addPage(
      pw.MultiPage(
        maxPages: options.maxPages,
        pageFormat: pageFormat,
        textDirection: textDirection,
        header: (context) => renderer._buildPageHeader(context, definition),
        footer: (context) =>
            renderer._buildPageFooter(context, definition, textDirection),
        build: (context) => [
          if (options.layoutStyle == ReportLayoutStyle.detailedCards)
            ...renderer._buildDetailedCards(
              definition,
              evaluated,
              textDirection,
            )
          else
            ...renderer._buildReportTables(
              definition,
              evaluated,
              textDirection,
            ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildPageHeader(
    pw.Context context,
    ReportDefinition definition,
  ) {
    final hasCustomColumns =
        (options.headerLeftText?.trim().isNotEmpty ?? false) ||
        (options.headerCenterText?.trim().isNotEmpty ?? false) ||
        (options.headerRightText?.trim().isNotEmpty ?? false);

    if (context.pageNumber > 1 &&
        definition.header == null &&
        !hasCustomColumns) {
      return pw.SizedBox(height: 12);
    }

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 16),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (hasCustomColumns) ...[
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    options.headerLeftText ?? '',
                    textAlign: pw.TextAlign.left,
                    style: pw.TextStyle(
                      fontSize: options.footerFontSize,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    options.headerCenterText ?? '',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: options.footerFontSize,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    options.headerRightText ?? '',
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(
                      fontSize: options.footerFontSize,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
          ],
          pw.Text(
            definition.title,
            style: pw.TextStyle(
              fontSize: options.titleFontSize,
              fontWeight: pw.FontWeight.bold,
              color: options.primaryColor,
            ),
          ),
          if (definition.subtitle case final sub? when sub.isNotEmpty) ...[
            pw.SizedBox(height: 4),
            pw.Text(
              sub,
              style: pw.TextStyle(
                fontSize: options.subtitleFontSize,
                color: PdfColors.grey700,
              ),
            ),
          ],
          if (definition.parameters.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Wrap(
              spacing: 12,
              runSpacing: 4,
              children: definition.parameters.entries.map((e) {
                return pw.Text(
                  '${e.key}: ${e.value}',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                );
              }).toList(),
            ),
          ],
          pw.SizedBox(height: 8),
          pw.Divider(color: options.primaryColor, thickness: 1),
        ],
      ),
    );
  }

  pw.Widget _buildPageFooter(
    pw.Context context,
    ReportDefinition definition,
    pw.TextDirection textDirection,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          if (options.includeTimestamp)
            _buildGeneratedAt(definition)
          else
            pw.SizedBox(),
          if (options.footerText case final customFooter?
              when customFooter.trim().isNotEmpty)
            pw.Expanded(
              child: pw.Text(
                customFooter,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: options.footerFontSize,
                  color: PdfColors.grey700,
                ),
              ),
            ),
          if (options.includePageNumbers)
            pw.Text(
              definition.isRtl
                  ? 'الصفحة ${context.pageNumber} من ${context.pagesCount}'
                  : 'Page ${context.pageNumber} of ${context.pagesCount}',
              style: pw.TextStyle(
                fontSize: options.footerFontSize,
                color: PdfColors.grey600,
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _buildGeneratedAt(ReportDefinition definition) {
    final generatedAt =
        '${DateTime.now().toUtc().toIso8601String().substring(0, 16).replaceFirst('T', ' ')} UTC';
    final style = pw.TextStyle(
      fontSize: options.footerFontSize,
      color: PdfColors.grey600,
    );

    if (!definition.isRtl) {
      return pw.Text('Generated: $generatedAt', style: style);
    }

    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text('تاريخ الإنشاء:', style: style),
        pw.SizedBox(width: 3),
        pw.Directionality(
          textDirection: pw.TextDirection.ltr,
          child: pw.Text(generatedAt, style: style),
        ),
      ],
    );
  }

  List<pw.Widget> _buildReportTables(
    ReportDefinition definition,
    EvaluatedReport evaluated,
    pw.TextDirection textDirection,
  ) {
    final isCompact = options.layoutStyle == ReportLayoutStyle.compactTable;
    final horizontalPadding = isCompact ? 4.0 : options.cellPadding;
    final verticalPadding = isCompact ? 2.5 : (options.cellPadding * 0.67);
    final headerFontSize = isCompact
        ? (options.headerFontSize - 1).clamp(7.0, 24.0)
        : options.headerFontSize;
    final bodyFontSize = isCompact
        ? (options.bodyFontSize - 1).clamp(6.5, 22.0)
        : options.bodyFontSize;
    final chunkSize = options.tableChunkSize < 1 ? 50 : options.tableChunkSize;

    final displayColumns = definition.isRtl
        ? definition.columns.reversed
        : definition.columns;

    pw.TableRow buildHeaderRow() {
      final headerCells = displayColumns.map((col) {
        return pw.Container(
          padding: pw.EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding + 1,
          ),
          alignment: _resolveAlignment(col.alignment, textDirection),
          child: pw.Text(
            col.label,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: headerFontSize,
              color: PdfColors.black,
            ),
          ),
        );
      }).toList();

      return pw.TableRow(
        decoration: pw.BoxDecoration(color: options.headerBackgroundColor),
        children: headerCells,
      );
    }

    pw.Table wrapTable(List<pw.TableRow> rows) => pw.Table(
      border: options.showGridLines
          ? pw.TableBorder.all(color: PdfColors.grey300, width: 0.5)
          : const pw.TableBorder(
              horizontalInside: pw.BorderSide(
                color: PdfColors.grey200,
                width: 0.5,
              ),
              bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
            ),
      children: rows,
    );

    final tables = <pw.Widget>[];
    var currentRows = <pw.TableRow>[buildHeaderRow()];
    var rowsInCurrentChunk = 0;

    void flushChunk({bool includeHeaderOnNext = true}) {
      if (currentRows.isNotEmpty) {
        tables.add(wrapTable(currentRows));
      }
      currentRows = includeHeaderOnNext
          ? <pw.TableRow>[buildHeaderRow()]
          : <pw.TableRow>[];
      rowsInCurrentChunk = 0;
    }

    // 2. Groups & Data Rows (chunked to keep package:pdf layout linear)
    for (final group in evaluated.groups) {
      if (group.groupLabel.isNotEmpty) {
        currentRows.add(
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey100),
            children: [
              pw.Container(
                padding: pw.EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: verticalPadding,
                ),
                child: pw.Text(
                  group.groupLabel,
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: bodyFontSize,
                    color: options.primaryColor,
                  ),
                ),
              ),
              for (var i = 1; i < definition.columns.length; i++) pw.SizedBox(),
            ],
          ),
        );
        rowsInCurrentChunk++;
      }

      for (var rowIdx = 0; rowIdx < group.rows.length; rowIdx++) {
        final row = group.rows[rowIdx];
        final rowCells = displayColumns.map((col) {
          final val = row[col.id];
          return pw.Container(
            padding: pw.EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            alignment: _resolveAlignment(col.alignment, textDirection),
            child: pw.Text(
              val.isNull ? '-' : val.displayValue,
              style: pw.TextStyle(fontSize: bodyFontSize),
            ),
          );
        }).toList();

        currentRows.add(
          pw.TableRow(
            decoration: options.stripedRows && rowIdx.isOdd
                ? pw.BoxDecoration(color: options.stripedRowColor)
                : null,
            children: rowCells,
          ),
        );
        rowsInCurrentChunk++;

        if (rowsInCurrentChunk >= chunkSize) {
          flushChunk();
        }
      }

      if (group.subtotals.isNotEmpty) {
        final subtotalCells = displayColumns.map((col) {
          final hasSubtotal = group.subtotals.containsKey(col.id);
          final text = hasSubtotal
              ? group.subtotals[col.id]!.displayValue
              : (col == definition.columns.first
                    ? (definition.isRtl ? 'الإجمالي الفرعي' : 'Subtotal')
                    : '');

          return pw.Container(
            padding: pw.EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            alignment: _resolveAlignment(col.alignment, textDirection),
            child: pw.Text(
              text,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: bodyFontSize,
                color: PdfColors.grey900,
              ),
            ),
          );
        }).toList();

        currentRows.add(
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: options.subtotalBackgroundColor,
            ),
            children: subtotalCells,
          ),
        );
        rowsInCurrentChunk++;
      }
    }

    // 3. Grand Totals Row
    if (evaluated.grandTotals.isNotEmpty) {
      final grandTotalCells = displayColumns.map((col) {
        final hasTotal = evaluated.grandTotals.containsKey(col.id);
        final text = hasTotal
            ? evaluated.grandTotals[col.id]!.displayValue
            : (col == definition.columns.first
                  ? (definition.isRtl ? 'الإجمالي الكلي' : 'Grand Total')
                  : '');

        return pw.Container(
          padding: pw.EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding + 1,
          ),
          alignment: _resolveAlignment(col.alignment, textDirection),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: headerFontSize,
              color: PdfColors.black,
            ),
          ),
        );
      }).toList();

      currentRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: grandTotalCells,
        ),
      );
    }

    if (currentRows.length > 1 || tables.isEmpty) {
      tables.add(wrapTable(currentRows));
    }

    return tables;
  }

  List<pw.Widget> _buildDetailedCards(
    ReportDefinition definition,
    EvaluatedReport evaluated,
    pw.TextDirection textDirection,
  ) {
    final widgets = <pw.Widget>[];
    for (final group in evaluated.groups) {
      if (group.groupLabel.isNotEmpty) {
        widgets.add(
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 6, bottom: 4),
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            color: options.headerBackgroundColor,
            child: pw.Text(
              group.groupLabel,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: options.headerFontSize,
                color: options.primaryColor,
              ),
            ),
          ),
        );
      }

      for (final row in group.rows) {
        widgets.add(
          pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 8),
            padding: pw.EdgeInsets.all(options.cellPadding + 2),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                for (final col in definition.columns)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 110,
                          child: pw.Text(
                            col.label,
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: options.bodyFontSize,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Expanded(
                          child: pw.Text(
                            row[col.id].isNull ? '-' : row[col.id].displayValue,
                            style: pw.TextStyle(
                              fontSize: options.bodyFontSize,
                              color: PdfColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      }
    }

    if (evaluated.grandTotals.isNotEmpty) {
      widgets.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 4),
          padding: pw.EdgeInsets.all(options.cellPadding + 2),
          color: PdfColors.grey200,
          child: pw.Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              pw.Text(
                definition.isRtl ? 'الإجمالي الكلي:' : 'Grand Total:',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: options.headerFontSize,
                ),
              ),
              for (final col in definition.columns)
                if (evaluated.grandTotals.containsKey(col.id))
                  pw.Text(
                    '${col.label}: ${evaluated.grandTotals[col.id]!.displayValue}',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: options.bodyFontSize,
                    ),
                  ),
            ],
          ),
        ),
      );
    }

    return widgets;
  }

  pw.Alignment _resolveAlignment(
    ColumnAlignment alignment,
    pw.TextDirection textDirection,
  ) {
    final isRtl = textDirection == pw.TextDirection.rtl;

    switch (alignment) {
      case ColumnAlignment.start:
        return isRtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft;
      case ColumnAlignment.center:
        return pw.Alignment.center;
      case ColumnAlignment.end:
        return isRtl ? pw.Alignment.centerLeft : pw.Alignment.centerRight;
    }
  }
}
