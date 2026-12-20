import 'package:test/test.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

void main() {
  group('AccountStatementExporter', () {
    final statement = AccountStatement(
      account: const AccountIdentity(
        key: 'subscriber:775670062',
        kind: AccountKind.subscriber,
        normalizedId: '775670062',
        displayName: 'احمد نصر احمد الظاهري',
      ),
      currency: 'ريال يمني',
      perspective: StatementPerspective.wallet,
      openingBalance: 0,
      totalDebit: 0,
      totalCredit: 10000,
      netBalance: 10000,
      lines: [
        AccountStatementLine(
          timestamp: DateTime(2026, 4, 24, 23, 9),
          referenceNumber: '17772828867905',
          operationType: OperationType.sharedTransfer,
          operationLabel: 'تحويل مشترك',
          debit: 0,
          credit: 10000,
          runningBalance: 10000,
          currency: 'ريال يمني',
          description: 'من حساب احمد نصر احمد الظاهري - 775670062',
        ),
      ],
    );

    const exporter = AccountStatementExporter();

    test('exports valid PDF, XLSX, and CSV bytes', () async {
      final pdfBytes = await exporter.toPdfBytes(statement);
      expect(pdfBytes, isNotEmpty);
      // PDF magic header "%PDF"
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      final xlsxBytes = await exporter.toXlsxBytes(statement);
      expect(xlsxBytes, isNotEmpty);
      // ZIP/XLSX magic header "PK"
      expect(String.fromCharCodes(xlsxBytes.take(2)), 'PK');

      final csvBytes = await exporter.toCsvBytes(statement);
      expect(csvBytes, isNotEmpty);
    });
  });
}
