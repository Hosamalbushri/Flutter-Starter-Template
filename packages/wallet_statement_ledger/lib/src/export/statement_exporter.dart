import 'package:document_engine/document_engine.dart';

import '../models/account_statement.dart';
import '../normalizer/account_normalizer.dart';
import '../normalizer/arabic_tafqeet.dart';

/// Exports an [AccountStatement] to PDF (Arabic RTL), Excel (`.xlsx`), or CSV
/// using `document_engine`, formatted as a cumulative accounting statement.
class AccountStatementExporter {
  const AccountStatementExporter({
    this.pdfRenderer = const PdfReportRenderer(),
    this.xlsxExporter = const XlsxExportAdapter(
      options: XlsxExportOptions(isRtl: true),
    ),
    this.csvExporter = const CsvExportAdapter(),
  });

  final PdfReportRenderer pdfRenderer;
  final XlsxExportAdapter xlsxExporter;
  final CsvExportAdapter csvExporter;

  String _shortCurrencyCode(String currency) {
    final norm = AccountNormalizer.normalizeCurrency(currency);
    return switch (norm) {
      'ريال يمني' => 'RY',
      'ريال سعودي' => 'SAR',
      'دولار أمريكي' => 'USD',
      _ => currency,
    };
  }

  String _formatDateOnly(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.year}';

  /// Builds the [DocumentDataset] representing [statement] using the
  /// cumulative accounting statement column layout.
  DocumentDataset buildDataset(AccountStatement statement) {
    final columns = <DocumentColumn>[
      const DocumentColumn(
        id: 'reference',
        label: 'الرقم',
        type: ColumnType.text,
        width: 1.75,
      ),
      const DocumentColumn(
        id: 'date',
        label: 'تاريخ السند',
        type: ColumnType.text,
        width: 1.15,
      ),
      const DocumentColumn(
        id: 'operation',
        label: 'نوع السند',
        type: ColumnType.text,
        width: 1.1,
      ),
      const DocumentColumn(
        id: 'currency',
        label: 'العملة',
        type: ColumnType.text,
        width: 0.55,
      ),
      const DocumentColumn(
        id: 'note',
        label: 'التفاصيل',
        type: ColumnType.text,
        width: 2.6,
      ),
      const DocumentColumn(
        id: 'debit',
        label: 'المدين',
        type: ColumnType.decimal,
        width: 1.0,
        groupLabel: 'بالعملة',
      ),
      const DocumentColumn(
        id: 'credit',
        label: 'الدائن',
        type: ColumnType.decimal,
        width: 1.0,
        groupLabel: 'بالعملة',
      ),
      const DocumentColumn(
        id: 'balance',
        label: 'الرصيد',
        type: ColumnType.decimal,
        width: 1.1,
        groupLabel: 'بالعملة',
      ),
      const DocumentColumn(
        id: 'dcFlag',
        label: '',
        type: ColumnType.text,
        width: 0.35,
        groupLabel: 'بالعملة',
      ),
    ];

    final rows = List<DocumentRow>.generate(statement.lines.length, (index) {
      final line = statement.lines[index];
      final absBalance = line.runningBalance.abs();
      final dcFlag = line.runningBalance >= 0 ? 'د' : 'م';

      final rawNote = line.note?.trim();
      final desc = line.description.trim();
      final detailsText =
          (rawNote != null && rawNote.isNotEmpty && !desc.contains(rawNote))
          ? '$desc — $rawNote'
          : desc;

      return DocumentRow.fromRaw(
        index: index,
        rawCells: {
          'reference': line.referenceNumber,
          'date': _formatDateOnly(line.timestamp),
          'operation': line.operationLabel,
          'currency': _shortCurrencyCode(line.currency),
          'note': detailsText,
          'debit': line.debit,
          'credit': line.credit,
          'balance': absBalance,
          'dcFlag': dcFlag,
        },
      );
    });

    return DocumentDataset(
      definition: DocumentDefinition(
        id: 'account_statement_${statement.account.normalizedId}',
        title: 'كشف حساب تراكمي بعملة الحساب',
        columns: columns,
      ),
      rows: rows,
    );
  }

  /// Builds the RTL [ReportDefinition] for [statement] and [dataset].
  ReportDefinition buildReportDefinition(
    AccountStatement statement,
    DocumentDataset dataset,
  ) {
    final fromStr = statement.fromDate != null
        ? _formatDateOnly(statement.fromDate!)
        : '-';
    final toStr = statement.toDate != null
        ? _formatDateOnly(statement.toDate!)
        : '-';
    final openingDebit = statement.openingBalance < 0
        ? AccountNormalizer.formatAmount(statement.openingBalance.abs())
        : '0.00';
    final openingCredit = statement.openingBalance >= 0
        ? AccountNormalizer.formatAmount(statement.openingBalance)
        : '0.00';
    final netDebit = statement.netBalance < 0
        ? AccountNormalizer.formatAmount(statement.netBalance.abs())
        : '0.00';
    final netCredit = statement.netBalance >= 0
        ? AccountNormalizer.formatAmount(statement.netBalance)
        : '0.00';

    return ReportDefinition(
      id: 'statement_${statement.account.normalizedId}',
      title: 'كشف حساب تراكمي بعملة الحساب',
      subtitle: 'من تاريخ: $fromStr   إلى تاريخ: $toStr',
      columns: dataset.definition.columns,
      textDirection: DocumentTextDirection.rtl,
      parameters: {
        'رقم الحساب': statement.account.normalizedId,
        'إسم الحساب': statement.account.displayName,
        'العملة': statement.currency,
      },
      summaryBlock: ReportSummaryBlock(
        titleLabel: 'بالعملة',
        debitLabel: 'مدين',
        creditLabel: 'دائن',
        rows: [
          ReportSummaryTableRow(
            label: 'إجمالي الحركة خلال الفترة',
            debit: AccountNormalizer.formatAmount(statement.totalDebit),
            credit: AccountNormalizer.formatAmount(statement.totalCredit),
          ),
          ReportSummaryTableRow(
            label: 'رصيد الفترة السابقة',
            debit: openingDebit,
            credit: openingCredit,
          ),
          ReportSummaryTableRow(
            label: 'الرصيد النهائي على مستوى العملة',
            debit: netDebit,
            credit: netCredit,
            isBold: true,
          ),
        ],
        amountInWords: ArabicTafqeet.formatAmount(
          statement.netBalance.abs(),
          statement.currency,
        ),
        noticeText:
            'يعتبر كشف الحساب هذا صحيحاً ما لم يردنا عليه أي اعتراض خلال فترة أسبوعين من تاريخه.',
      ),
      footer: const ReportHeaderFooter(
        leftText: 'المحاسب          المراجع          المدير المالي',
        includePageNumber: true,
        includeDate: true,
      ),
    );
  }

  /// Renders [statement] to an Arabic RTL PDF document.
  Future<List<int>> toPdfBytes(AccountStatement statement) {
    final dataset = buildDataset(statement);
    final definition = buildReportDefinition(statement, dataset);
    return pdfRenderer.render(definition, dataset);
  }

  /// Exports [statement] to an RTL Excel (`.xlsx`) workbook.
  Future<List<int>> toXlsxBytes(AccountStatement statement) {
    final dataset = buildDataset(statement);
    return xlsxExporter.export(
      dataset,
      const ExportDefinition(sheetName: 'كشف الحساب'),
    );
  }

  /// Exports [statement] to CSV bytes.
  Future<List<int>> toCsvBytes(AccountStatement statement) {
    final dataset = buildDataset(statement);
    return csvExporter.export(dataset, const ExportDefinition());
  }
}
