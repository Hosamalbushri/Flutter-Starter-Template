import 'package:document_engine/document_engine.dart';

import '../models/account_statement.dart';

/// Exports an [AccountStatement] to PDF (Arabic RTL), Excel (`.xlsx`), or CSV
/// using `document_engine`.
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

  /// Builds the [DocumentDataset] representing [statement].
  DocumentDataset buildDataset(AccountStatement statement) {
    final columns = <DocumentColumn>[
      const DocumentColumn(
        id: 'date',
        label: 'التاريخ',
        type: DocumentValueType.text,
      ),
      const DocumentColumn(
        id: 'reference',
        label: 'الرقم المرجعي',
        type: DocumentValueType.text,
      ),
      const DocumentColumn(
        id: 'operation',
        label: 'العملية',
        type: DocumentValueType.text,
      ),
      const DocumentColumn(
        id: 'debit',
        label: 'مدين',
        type: DocumentValueType.decimal,
      ),
      const DocumentColumn(
        id: 'credit',
        label: 'دائن',
        type: DocumentValueType.decimal,
      ),
      const DocumentColumn(
        id: 'balance',
        label: 'الرصيد',
        type: DocumentValueType.decimal,
      ),
      const DocumentColumn(
        id: 'note',
        label: 'البيان / الملاحظة',
        type: DocumentValueType.text,
      ),
    ];

    final rows = statement.lines.map((line) {
      final formattedDate =
          '${line.timestamp.day.toString().padLeft(2, '0')}/'
          '${line.timestamp.month.toString().padLeft(2, '0')}/'
          '${line.timestamp.year} '
          '(${line.timestamp.hour.toString().padLeft(2, '0')}:'
          '${line.timestamp.minute.toString().padLeft(2, '0')})';

      return DocumentRow({
        'date': DocumentValue.text(formattedDate),
        'reference': DocumentValue.text(line.referenceNumber),
        'operation': DocumentValue.text(line.operationLabel),
        'debit': DocumentValue.decimal(line.debit.toStringAsFixed(2)),
        'credit': DocumentValue.decimal(line.credit.toStringAsFixed(2)),
        'balance': DocumentValue.decimal(
          line.runningBalance.toStringAsFixed(2),
        ),
        'note': DocumentValue.text(line.note ?? line.description),
      });
    }).toList();

    return DocumentDataset(
      definition: DocumentDefinition(
        id: 'account_statement_${statement.account.normalizedId}',
        title: 'كشف حساب: ${statement.account.displayName}',
        columns: columns,
      ),
      rows: rows,
    );
  }

  /// Renders [statement] to an Arabic RTL PDF document.
  Future<List<int>> toPdfBytes(AccountStatement statement) {
    final dataset = buildDataset(statement);
    final definition = ReportDefinition(
      id: 'statement_${statement.account.normalizedId}',
      title: 'كشف حساب: ${statement.account.displayName}',
      subtitle:
          'المعرّف: ${statement.account.normalizedId} | العملة: ${statement.currency} | الصافي: ${statement.netBalance.toStringAsFixed(2)}',
      columns: dataset.definition.columns,
      textDirection: DocumentTextDirection.rtl,
      summaries: const [
        ReportSummary(
          columnId: 'debit',
          function: SummaryFunction.sum,
          label: 'إجمالي المدين',
        ),
        ReportSummary(
          columnId: 'credit',
          function: SummaryFunction.sum,
          label: 'إجمالي الدائن',
        ),
      ],
    );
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
