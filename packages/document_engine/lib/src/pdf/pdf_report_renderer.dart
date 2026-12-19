import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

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

    final hasSendableColumns = definition.columns.every(
      (c) => c.validator == null,
    );
    final canUseIsolate =
        !const bool.fromEnvironment('dart.library.js_interop') &&
        options.baseFont == null &&
        options.boldFont == null &&
        hasSendableColumns;

    if (canUseIsolate && onProgress == null && definition.filter == null) {
      final bytes = await _PdfRenderWorker.instance.renderRaw(
        definition,
        dataset,
        options,
        engine,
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
      pdfBytes = await _PdfRenderWorker.instance.renderEvaluated(
        sendableDefinition,
        evaluated,
        options,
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
    final needsBundledFont =
        (options.baseFont == null && options.baseFontBytes == null) ||
        (options.boldFont == null && options.boldFontBytes == null);
    final (resolvedRegular, resolvedBold) = needsBundledFont
        ? BundledPdfFonts.resolve(options.fontFamily)
        : (null, null);
    final customRegular = options.baseFontBytes != null
        ? _resolveCachedTtfFont(options.baseFontBytes!)
        : null;
    final customBold = options.boldFontBytes != null
        ? _resolveCachedTtfFont(options.boldFontBytes!)
        : customRegular;
    final doc = pw.Document(
      title: definition.title,
      author: definition.metadata.author,
      subject: definition.subtitle,
      theme: pw.ThemeData.withFont(
        base: options.baseFont ?? customRegular ?? resolvedRegular,
        bold: options.boldFont ?? customBold ?? resolvedBold,
      ),
    );

    final pageFormat = options.resolvePageFormat();
    final textDirection = definition.isRtl
        ? pw.TextDirection.rtl
        : pw.TextDirection.ltr;

    final logoBytes = _decodeLogo(options.headerCenterLogoBase64);
    final sharedLogoImage = logoBytes != null
        ? pw.MemoryImage(logoBytes)
        : null;

    doc.addPage(
      pw.MultiPage(
        maxPages: options.maxPages,
        pageFormat: pageFormat,
        textDirection: textDirection,
        header: (context) =>
            renderer._buildPageHeader(context, definition, sharedLogoImage),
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
          if (definition.summaryBlock case final summary?)
            renderer._buildSummaryBlock(summary, textDirection),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildPageHeader(
    pw.Context context,
    ReportDefinition definition,
    pw.MemoryImage? sharedLogoImage,
  ) {
    final hasCustomColumns =
        (options.headerLeftText?.trim().isNotEmpty ?? false) ||
        (options.headerCenterText?.trim().isNotEmpty ?? false) ||
        (options.headerRightText?.trim().isNotEmpty ?? false) ||
        sharedLogoImage != null;

    if (context.pageNumber > 1 &&
        (!options.repeatHeaderOnAllPages ||
            (definition.header == null && !hasCustomColumns))) {
      return pw.SizedBox(height: 8);
    }

    final headerTextStyle = pw.TextStyle(
      fontSize: options.footerFontSize + 1,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.black,
    );

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          if (hasCustomColumns) ...[
            pw.Directionality(
              textDirection: pw.TextDirection.ltr,
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    flex: 3,
                    child: pw.Align(
                      alignment: pw.Alignment.centerLeft,
                      child: pw.Text(
                        options.headerLeftText ?? '',
                        textAlign: pw.TextAlign.left,
                        style: headerTextStyle,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    flex: 2,
                    child: sharedLogoImage != null
                        ? pw.Center(
                            child: pw.SizedBox(
                              height: 56,
                              child: pw.Image(
                                sharedLogoImage,
                                height: 56,
                                fit: pw.BoxFit.contain,
                              ),
                            ),
                          )
                        : pw.Text(
                            options.headerCenterText ?? '',
                            textAlign: pw.TextAlign.center,
                            style: headerTextStyle,
                          ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    flex: 3,
                    child: pw.Directionality(
                      textDirection: pw.TextDirection.rtl,
                      child: pw.Align(
                        alignment: pw.Alignment.centerRight,
                        child: pw.Text(
                          options.headerRightText ?? '',
                          textAlign: pw.TextAlign.right,
                          style: headerTextStyle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Divider(color: PdfColors.black, thickness: 1.2, height: 1),
            pw.SizedBox(height: 6),
          ],
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Text(
                  definition.title,
                  style: pw.TextStyle(
                    fontSize: options.subtitleFontSize + 2,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.black,
                  ),
                ),
              ),
              if (definition.subtitle case final sub? when sub.isNotEmpty)
                pw.Text(
                  sub,
                  style: pw.TextStyle(
                    fontSize: options.bodyFontSize + 0.5,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey800,
                  ),
                ),
            ],
          ),
          if (definition.parameters.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 0.7),
              ),
              child: pw.Wrap(
                spacing: 16,
                runSpacing: 4,
                children: definition.parameters.entries.map((e) {
                  return pw.Row(
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Text(
                        '${e.key}: ',
                        style: pw.TextStyle(
                          fontSize: options.bodyFontSize,
                          color: PdfColors.grey800,
                        ),
                      ),
                      pw.Text(
                        '${e.value}',
                        style: pw.TextStyle(
                          fontSize: options.bodyFontSize,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.black,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ] else if (!hasCustomColumns) ...[
            pw.SizedBox(height: 4),
            pw.Divider(color: PdfColors.black, thickness: 1, height: 1),
          ],
        ],
      ),
    );
  }

  static Uint8List? _decodeLogo(String? encoded) {
    if (encoded == null || encoded.trim().isEmpty) return null;
    try {
      return base64Decode(encoded.trim());
    } on Object {
      return null;
    }
  }

  pw.Widget _buildPageFooter(
    pw.Context context,
    ReportDefinition definition,
    pw.TextDirection textDirection,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.black, width: 0.7),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Align(
              alignment: definition.isRtl
                  ? pw.Alignment.centerRight
                  : pw.Alignment.centerLeft,
              child: (options.footerText?.trim().isNotEmpty ?? false)
                  ? pw.Text(
                      options.footerText!.trim(),
                      style: pw.TextStyle(
                        fontSize: options.footerFontSize,
                        color: PdfColors.grey800,
                      ),
                    )
                  : pw.SizedBox(),
            ),
          ),
          if (options.includePageNumbers)
            pw.Text(
              definition.isRtl
                  ? 'صفحة ${context.pageNumber} من ${context.pagesCount}'
                  : 'Page ${context.pageNumber} of ${context.pagesCount}',
              style: pw.TextStyle(
                fontSize: options.footerFontSize,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
          pw.Expanded(
            child: pw.Align(
              alignment: definition.isRtl
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: options.includeTimestamp
                  ? _buildGeneratedAt(definition)
                  : pw.SizedBox(),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildGeneratedAt(ReportDefinition definition) {
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final yyyy = now.year.toString();
    final hh = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final formatted = '$dd-$mm-$yyyy $hh:$min:$ss';

    return pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Text(
        formatted,
        style: pw.TextStyle(
          fontSize: options.footerFontSize,
          color: PdfColors.black,
        ),
      ),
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

    final displayColumns =
        (definition.isRtl ? definition.columns.reversed : definition.columns)
            .toList(growable: false);

    // Group consecutive columns that share a non-null [DocumentColumn.groupLabel].
    final columnGroups = <({String? groupLabel, List<DocumentColumn> cols})>[];
    for (final col in displayColumns) {
      final groupLabel = col.groupLabel;
      if (groupLabel != null &&
          columnGroups.isNotEmpty &&
          columnGroups.last.groupLabel == groupLabel) {
        columnGroups.last.cols.add(col);
      } else {
        columnGroups.add((groupLabel: groupLabel, cols: [col]));
      }
    }

    final headerBg =
        options.headerBackgroundColor == const PdfColor.fromInt(0xFFF5F5F5)
        ? const PdfColor.fromInt(0xFFE8EBEF)
        : options.headerBackgroundColor;

    pw.Widget buildCellText(
      String text,
      DocumentColumn col, {
      required bool isBold,
      double? fontSize,
      double verticalPad = 0,
      double horizontalPad = 0,
      pw.Alignment? overrideAlignment,
    }) {
      final isNegative = _isNegativeNumberText(text);
      return pw.Container(
        padding: pw.EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: verticalPad,
        ),
        alignment:
            overrideAlignment ??
            _resolveAlignment(col.alignment, textDirection),
        child: pw.Text(
          text,
          textDirection: textDirection,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: fontSize ?? bodyFontSize,
            fontWeight: (isBold || isNegative)
                ? pw.FontWeight.bold
                : pw.FontWeight.normal,
            color: isNegative ? _negativeTextColor : PdfColors.black,
          ),
        ),
      );
    }

    int colFlex(DocumentColumn col) =>
        ((col.width ?? 1.0) * 100).round().clamp(1, 10000);

    pw.Widget buildGroupRowCells(
      List<DocumentColumn> subCols,
      String Function(DocumentColumn col) textForCol, {
      required bool isBold,
      double? fontSize,
    }) {
      final innerBorderColor = options.showGridLines
          ? PdfColors.black
          : PdfColors.grey400;
      final innerBorderWidth = options.showGridLines ? 0.6 : 0.5;
      final borderSide = pw.BorderSide(
        color: innerBorderColor,
        width: innerBorderWidth,
      );
      return pw.Directionality(
        textDirection: pw.TextDirection.ltr,
        child: pw.Stack(
          children: [
            pw.Positioned.fill(
              child: pw.Row(
                children: [
                  for (var i = 0; i < subCols.length; i++)
                    pw.Expanded(
                      flex: colFlex(subCols[i]),
                      child: pw.Container(
                        decoration: i < subCols.length - 1
                            ? pw.BoxDecoration(
                                border: pw.Border(right: borderSide),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            pw.Row(
              children: [
                for (final subCol in subCols)
                  pw.Expanded(
                    flex: colFlex(subCol),
                    child: buildCellText(
                      textForCol(subCol),
                      subCol,
                      isBold: isBold,
                      fontSize: fontSize,
                      horizontalPad: horizontalPadding * 0.5,
                      verticalPad: verticalPadding,
                      overrideAlignment: pw.Alignment.center,
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    pw.Widget buildGroupedSubHeaders(
      List<DocumentColumn> subCols, {
      required double fontSize,
    }) {
      final segments = <({String label, int flex})>[];
      var pendingLeadingFlex = 0;
      for (final col in subCols) {
        final flex = colFlex(col);
        if (col.label.trim().isEmpty) {
          if (segments.isEmpty) {
            pendingLeadingFlex += flex;
          } else {
            final prev = segments.removeLast();
            segments.add((label: prev.label, flex: prev.flex + flex));
          }
        } else {
          segments.add((label: col.label, flex: flex + pendingLeadingFlex));
          pendingLeadingFlex = 0;
        }
      }
      if (segments.isEmpty) {
        return pw.SizedBox();
      }
      final innerBorderColor = options.showGridLines
          ? PdfColors.black
          : PdfColors.grey400;
      final innerBorderWidth = options.showGridLines ? 0.6 : 0.5;
      final borderSide = pw.BorderSide(
        color: innerBorderColor,
        width: innerBorderWidth,
      );
      return pw.Directionality(
        textDirection: pw.TextDirection.ltr,
        child: pw.Stack(
          children: [
            pw.Positioned.fill(
              child: pw.Row(
                children: [
                  for (var i = 0; i < segments.length; i++)
                    pw.Expanded(
                      flex: segments[i].flex,
                      child: pw.Container(
                        decoration: i < segments.length - 1
                            ? pw.BoxDecoration(
                                border: pw.Border(right: borderSide),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            pw.Row(
              children: [
                for (final seg in segments)
                  pw.Expanded(
                    flex: seg.flex,
                    child: pw.Container(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: horizontalPadding * 0.5,
                        vertical: verticalPadding,
                      ),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        seg.label,
                        textDirection: textDirection,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: fontSize,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.black,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    pw.TableRow buildHeaderRow() {
      final headerCells = columnGroups.map((group) {
        if (group.groupLabel == null || group.cols.length == 1) {
          final col = group.cols.first;
          return pw.Container(
            padding: pw.EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding + 1.5,
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              col.label,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: headerFontSize,
                color: PdfColors.black,
              ),
            ),
          );
        }

        return pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: pw.EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.black, width: 0.6),
                ),
              ),
              alignment: pw.Alignment.center,
              child: pw.Text(
                group.groupLabel!,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: headerFontSize,
                  color: PdfColors.black,
                ),
              ),
            ),
            buildGroupedSubHeaders(
              group.cols,
              fontSize: headerFontSize - 0.5,
            ),
          ],
        );
      }).toList();

      return pw.TableRow(
        repeat: options.repeatTableHeaderOnAllPages,
        decoration: pw.BoxDecoration(color: headerBg),
        children: headerCells,
      );
    }

    final hasGroupedColumns = columnGroups.any(
      (g) => g.groupLabel != null && g.cols.length > 1,
    );

    pw.Table wrapTable(List<pw.TableRow> rows) => pw.Table(
      defaultVerticalAlignment: hasGroupedColumns
          ? pw.TableCellVerticalAlignment.full
          : pw.TableCellVerticalAlignment.middle,
      columnWidths: {
        for (var i = 0; i < columnGroups.length; i++)
          i: pw.FlexColumnWidth(
            hasGroupedColumns &&
                    columnGroups[i].groupLabel != null &&
                    columnGroups[i].cols.length > 1
                ? columnGroups[i].cols.fold<double>(
                    0,
                    (sum, c) =>
                        sum +
                        (c.width != null && c.width! > 0 ? c.width! : 0.85),
                  )
                : (columnGroups[i].cols.first.width != null &&
                          columnGroups[i].cols.first.width! > 0
                      ? columnGroups[i].cols.first.width!
                      : (columnGroups[i].cols.first.id == 'name' ? 2.2 : 1.0)),
          ),
      },
      border: options.showGridLines
          ? pw.TableBorder.all(color: PdfColors.black, width: 0.6)
          : const pw.TableBorder(
              horizontalInside: pw.BorderSide(
                color: PdfColors.grey400,
                width: 0.5,
              ),
              bottom: pw.BorderSide(color: PdfColors.black, width: 0.6),
            ),
      children: rows,
    );

    final tables = <pw.Widget>[];
    var currentRows = <pw.TableRow>[buildHeaderRow()];
    var rowsInCurrentChunk = 0;

    void flushChunk({bool? includeHeaderOnNext}) {
      final repeatHeader =
          includeHeaderOnNext ?? options.repeatTableHeaderOnAllPages;
      if (currentRows.isNotEmpty) {
        tables.add(wrapTable(currentRows));
      }
      currentRows = repeatHeader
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
              for (var i = 1; i < columnGroups.length; i++) pw.SizedBox(),
            ],
          ),
        );
        rowsInCurrentChunk++;
      }

      for (var rowIdx = 0; rowIdx < group.rows.length; rowIdx++) {
        final row = group.rows[rowIdx];
        final rowCells = columnGroups.map((colGroup) {
          if (colGroup.groupLabel == null || colGroup.cols.length == 1) {
            final col = colGroup.cols.first;
            final val = row[col.id];
            final display = val.isNull ? '-' : val.displayValue;
            return buildCellText(
              display,
              col,
              isBold: false,
              horizontalPad: horizontalPadding,
              verticalPad: verticalPadding,
            );
          }
          return buildGroupRowCells(
            colGroup.cols,
            (subCol) {
              final val = row[subCol.id];
              return val.isNull ? '-' : val.displayValue;
            },
            isBold: false,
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
          flushChunk(includeHeaderOnNext: false);
        }
      }

      if (group.subtotals.isNotEmpty) {
        final subtotalCells = columnGroups.map((colGroup) {
          if (colGroup.groupLabel == null || colGroup.cols.length == 1) {
            final col = colGroup.cols.first;
            final hasSubtotal = group.subtotals.containsKey(col.id);
            final text = hasSubtotal
                ? group.subtotals[col.id]!.displayValue
                : (col == definition.columns.first
                      ? (definition.isRtl ? 'الإجمالي الفرعي' : 'Subtotal')
                      : '');
            return buildCellText(
              text,
              col,
              isBold: true,
              horizontalPad: horizontalPadding,
              verticalPad: verticalPadding,
            );
          }
          return buildGroupRowCells(
            colGroup.cols,
            (subCol) => group.subtotals.containsKey(subCol.id)
                ? group.subtotals[subCol.id]!.displayValue
                : '',
            isBold: true,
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
    if (definition.summaryBlock == null && evaluated.grandTotals.isNotEmpty) {
      final grandTotalCells = columnGroups.map((colGroup) {
        if (colGroup.groupLabel == null || colGroup.cols.length == 1) {
          final col = colGroup.cols.first;
          final hasTotal = evaluated.grandTotals.containsKey(col.id);
          final text = hasTotal
              ? evaluated.grandTotals[col.id]!.displayValue
              : (col == definition.columns.first
                    ? (definition.isRtl ? 'الإجمالي الكلي' : 'Grand Total')
                    : '');
          return buildCellText(
            text,
            col,
            isBold: true,
            fontSize: headerFontSize,
            horizontalPad: horizontalPadding,
            verticalPad: verticalPadding + 1,
          );
        }
        return buildGroupRowCells(
          colGroup.cols,
          (subCol) => evaluated.grandTotals.containsKey(subCol.id)
              ? evaluated.grandTotals[subCol.id]!.displayValue
              : '',
          isBold: true,
          fontSize: headerFontSize,
        );
      }).toList();

      currentRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            color: PdfColor.fromInt(0xFFDCE1E7),
          ),
          children: grandTotalCells,
        ),
      );
    }

    if (currentRows.length > 1 || tables.isEmpty) {
      tables.add(wrapTable(currentRows));
    }

    return tables;
  }

  pw.Widget _buildSummaryBlock(
    ReportSummaryBlock summary,
    pw.TextDirection textDirection,
  ) {
    final isCompact = options.layoutStyle == ReportLayoutStyle.compactTable;
    final horizontalPadding = isCompact ? 4.0 : options.cellPadding;
    final verticalPadding = isCompact ? 3.0 : (options.cellPadding * 0.75);
    final headerFontSize = isCompact
        ? (options.headerFontSize - 1).clamp(7.0, 24.0)
        : options.headerFontSize;
    final bodyFontSize = isCompact
        ? (options.bodyFontSize - 1).clamp(6.5, 22.0)
        : options.bodyFontSize;
    final isRtl = textDirection == pw.TextDirection.rtl;
    const borderSide = pw.BorderSide(color: PdfColors.black, width: 0.6);

    pw.Widget cell(
      String text, {
      required bool isBold,
      required double fontSize,
    }) {
      return pw.Container(
        padding: pw.EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        alignment: pw.Alignment.center,
        child: pw.Text(
          text,
          textDirection: textDirection,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: PdfColors.black,
          ),
        ),
      );
    }

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        children: isRtl
            ? [
                cell(
                  summary.creditLabel,
                  isBold: true,
                  fontSize: headerFontSize,
                ),
                cell(
                  summary.debitLabel,
                  isBold: true,
                  fontSize: headerFontSize,
                ),
                cell(
                  summary.titleLabel,
                  isBold: true,
                  fontSize: headerFontSize,
                ),
              ]
            : [
                cell(
                  summary.titleLabel,
                  isBold: true,
                  fontSize: headerFontSize,
                ),
                cell(
                  summary.debitLabel,
                  isBold: true,
                  fontSize: headerFontSize,
                ),
                cell(
                  summary.creditLabel,
                  isBold: true,
                  fontSize: headerFontSize,
                ),
              ],
      ),
      for (final row in summary.rows)
        pw.TableRow(
          children: isRtl
              ? [
                  cell(row.credit, isBold: row.isBold, fontSize: bodyFontSize),
                  cell(row.debit, isBold: row.isBold, fontSize: bodyFontSize),
                  cell(row.label, isBold: row.isBold, fontSize: bodyFontSize),
                ]
              : [
                  cell(row.label, isBold: row.isBold, fontSize: bodyFontSize),
                  cell(row.debit, isBold: row.isBold, fontSize: bodyFontSize),
                  cell(row.credit, isBold: row.isBold, fontSize: bodyFontSize),
                ],
        ),
    ];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Directionality(
          textDirection: pw.TextDirection.ltr,
          child: pw.Table(
            border: const pw.TableBorder(
              left: borderSide,
              right: borderSide,
              bottom: borderSide,
              horizontalInside: borderSide,
              verticalInside: borderSide,
            ),
            columnWidths: isRtl
                ? const {
                    0: pw.FlexColumnWidth(2.25),
                    1: pw.FlexColumnWidth(2.25),
                    2: pw.FlexColumnWidth(5.5),
                  }
                : const {
                    0: pw.FlexColumnWidth(5.5),
                    1: pw.FlexColumnWidth(2.25),
                    2: pw.FlexColumnWidth(2.25),
                  },
            children: tableRows,
          ),
        ),
        if (summary.amountInWords case final words?
            when words.trim().isNotEmpty)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                left: borderSide,
                right: borderSide,
                bottom: borderSide,
              ),
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              words,
              textDirection: textDirection,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: bodyFontSize,
                color: PdfColors.black,
              ),
            ),
          ),
        if (summary.noticeText case final notice? when notice.trim().isNotEmpty)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                left: borderSide,
                right: borderSide,
                bottom: borderSide,
              ),
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              notice,
              textDirection: textDirection,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: (bodyFontSize - 0.8).clamp(6.0, 18.0),
                color: PdfColors.black,
              ),
            ),
          ),
      ],
    );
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

  static const PdfColor _negativeTextColor = PdfColor.fromInt(0xFFB71C1C);

  static bool _isNegativeNumberText(String text) {
    final len = text.length;
    if (len == 0) return false;
    var start = 0;
    while (start < len && text.codeUnitAt(start) <= 0x20) {
      start++;
    }
    if (start >= len || text.codeUnitAt(start) != 0x2D /* '-' */ ) {
      return false;
    }
    var end = len - 1;
    while (end > start && text.codeUnitAt(end) <= 0x20) {
      end--;
    }
    var hasNonZeroDigit = false;
    var hasDot = false;
    for (var i = start + 1; i <= end; i++) {
      final cu = text.codeUnitAt(i);
      if (cu >= 0x31 && cu <= 0x39) {
        hasNonZeroDigit = true;
      } else if (cu == 0x30 || cu == 0x2C /* ',' */ ) {
        continue;
      } else if (cu == 0x2E /* '.' */ && !hasDot) {
        hasDot = true;
      } else {
        return false;
      }
    }
    return hasNonZeroDigit;
  }
}

final Map<int, pw.Font> _cachedCustomFonts = <int, pw.Font>{};

pw.Font _resolveCachedTtfFont(Uint8List bytes) {
  final sampleEnd = bytes.length < 64 ? bytes.length : 64;
  var sig = bytes.length;
  for (var i = 0; i < sampleEnd; i += 4) {
    sig = Object.hash(sig, bytes[i]);
  }
  return _cachedCustomFonts[sig] ??= pw.Font.ttf(ByteData.sublistView(bytes));
}

/// Persistent worker Isolate for PDF generation so bundled & custom TTF fonts
/// are decoded and parsed once per session instead of on every render.
final class _PdfRenderWorker {
  _PdfRenderWorker._();

  static final _PdfRenderWorker instance = _PdfRenderWorker._();

  Future<SendPort>? _workerPortFuture;

  Future<SendPort> _ensurePort() {
    return _workerPortFuture ??= _spawn();
  }

  Future<SendPort> _spawn() async {
    final initPort = ReceivePort();
    await Isolate.spawn(_pdfWorkerEntry, initPort.sendPort);
    final sendPort = await initPort.first as SendPort;
    initPort.close();
    return sendPort;
  }

  Future<List<int>> renderRaw(
    ReportDefinition definition,
    DocumentDataset dataset,
    PdfReportOptions options,
    ReportEngine engine,
  ) => _send((
    isEvaluated: false,
    definition: definition,
    dataset: dataset,
    evaluated: null,
    options: options,
    engine: engine,
  ));

  Future<List<int>> renderEvaluated(
    ReportDefinition definition,
    EvaluatedReport evaluated,
    PdfReportOptions options,
  ) => _send((
    isEvaluated: true,
    definition: definition,
    dataset: null,
    evaluated: evaluated,
    options: options,
    engine: null,
  ));

  Future<List<int>> _send(
    ({
      bool isEvaluated,
      ReportDefinition definition,
      DocumentDataset? dataset,
      EvaluatedReport? evaluated,
      PdfReportOptions options,
      ReportEngine? engine,
    })
    payload,
  ) async {
    final SendPort port;
    try {
      port = await _ensurePort();
    } catch (_) {
      _workerPortFuture = null;
      rethrow;
    }

    final replyPort = ReceivePort();
    try {
      port.send((replyPort.sendPort, payload));
      final response = await replyPort.first;
      if (response is Uint8List) return response;
      if (response is List<int>) return response;
      if (response is String) throw StateError(response);
      throw StateError('Unexpected PDF worker response: $response');
    } finally {
      replyPort.close();
    }
  }
}

Future<void> _pdfWorkerEntry(SendPort mainPort) async {
  final port = ReceivePort();
  mainPort.send(port.sendPort);

  await for (final message in port) {
    if (message
        is! (
          SendPort,
          ({
            bool isEvaluated,
            ReportDefinition definition,
            DocumentDataset? dataset,
            EvaluatedReport? evaluated,
            PdfReportOptions options,
            ReportEngine? engine,
          }),
        )) {
      continue;
    }
    final (replyPort, payload) = message;
    try {
      final List<int> bytes;
      if (payload.isEvaluated) {
        bytes = await PdfReportRenderer._renderEvaluatedInIsolate(
          payload.definition,
          payload.evaluated!,
          payload.options,
        );
      } else {
        bytes = await PdfReportRenderer._renderInIsolate(
          payload.definition,
          payload.dataset!,
          payload.options,
          payload.engine!,
        );
      }
      replyPort.send(Uint8List.fromList(bytes));
    } on Object catch (e) {
      replyPort.send(e.toString());
    }
  }
}
