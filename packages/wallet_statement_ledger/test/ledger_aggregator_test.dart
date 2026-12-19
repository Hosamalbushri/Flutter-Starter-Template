import 'dart:typed_data';

import 'package:excel_plus/excel_plus.dart';
import 'package:test/test.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

Uint8List _buildStatementXlsx({
  required String periodLine,
  required List<List<Object?>> txRows,
}) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet()!;
  excel.rename(defaultSheet, 'Transactions');
  final sheet = excel['Transactions'];

  sheet.appendRow([TextCellValue('اسم العميل: حسام حازم علي مصلح البشاري')]);
  sheet.appendRow([TextCellValue(periodLine)]);
  sheet.appendRow([
    TextCellValue('مدين'),
    TextCellValue('دائن'),
    TextCellValue('العملة'),
    TextCellValue('التاريخ'),
    TextCellValue('العملية'),
    TextCellValue('الرصيد'),
    TextCellValue('الرقم المرجعي'),
    TextCellValue('البيان'),
  ]);

  for (final row in txRows) {
    sheet.appendRow(
      row.map((v) => TextCellValue(v?.toString() ?? '')).toList(),
    );
  }

  return Uint8List.fromList(excel.encode()!);
}

void main() {
  const processor = WalletLedgerProcessor();

  group('WalletLedgerProcessor & StatementWorkbookReader', () {
    test(
      'merges overlapping xlsx files, deduplicates by (ref, currency), and preserves multi-currency FX',
      () {
        final file1 = _buildStatementXlsx(
          periodLine:
              'عمليات بين تاريخين 21-04-2026 - 22-06-2026 / رقم الحساب: 773939279',
          txRows: [
            [
              '0',
              '10,000',
              'ريال يمني',
              '24/04/2026 (23:09)',
              'تحويل مشترك',
              '10,000',
              '17772828867905',
              'من حساب احمد نصر احمد الظاهري - 775670062',
            ],
            // Overlapping row 1 (YER)
            [
              '0',
              '69,750',
              'ريال يمني',
              '07/06/2026 (22:07)',
              'تحويل بين حساباتي',
              '79,750',
              '17811479521147',
              'مصارفة 500 ريال سعودي  بسعر 139.5',
            ],
            // Overlapping row 2 (SAR with same ref as YER!)
            [
              '500',
              '0',
              'ريال سعودي',
              '07/06/2026 (22:07)',
              'تحويل بين حساباتي',
              '0',
              '17811479521147',
              'مصارفة بسعر 139.5 ويقابلها 69,750 ريال يمني',
            ],
          ],
        );

        final file2 = _buildStatementXlsx(
          periodLine:
              'عمليات بين تاريخين 03-06-2026 - 04-08-2026 / رقم الحساب: 773939279',
          txRows: [
            // Duplicate YER FX row
            [
              '0',
              '69,750',
              'ريال يمني',
              '07/06/2026 (22:07)',
              'تحويل بين حساباتي',
              '79,750',
              '17811479521147',
              'مصارفة 500 ريال سعودي  بسعر 139.5',
            ],
            // Duplicate SAR FX row
            [
              '500',
              '0',
              'ريال سعودي',
              '07/06/2026 (22:07)',
              'تحويل بين حساباتي',
              '0',
              '17811479521147',
              'مصارفة بسعر 139.5 ويقابلها 69,750 ريال يمني',
            ],
            // New row in file 2 for same subscriber
            [
              '0',
              '5,000',
              'ريال يمني',
              '30/06/2026 (21:05)',
              'تحويل مشترك',
              '84,750',
              '17831719759763',
              'من حساب احمد نصر احمد الظاهري - 775670062/المركز',
            ],
          ],
        );

        final ledger = processor.processExcelFiles([file1, file2]);

        expect(ledger.sourceMetadata, hasLength(2));
        expect(
          ledger.sourceMetadata.first.customerName,
          'حسام حازم علي مصلح البشاري',
        );
        expect(ledger.sourceMetadata.first.accountNumber, '773939279');

        // 3 + 3 = 6 total rows; 2 overlapping rows skipped -> 4 unique transactions
        expect(ledger.duplicatesSkipped, 2);
        expect(ledger.transactions, hasLength(4));
        expect(ledger.currencies, ['ريال سعودي', 'ريال يمني']);
        expect(ledger.continuityGaps, isEmpty);

        // Check subscriber statement for 775670062
        final statements = ledger.buildStatements(
          accountKey: 'subscriber:775670062',
        );
        expect(statements, hasLength(1));
        final stmt = statements.first;
        expect(stmt.account.displayName, 'احمد نصر احمد الظاهري');
        expect(stmt.transactionCount, 2);
        expect(stmt.totalCredit, 15000);
        expect(stmt.totalDebit, 0);
        expect(stmt.netBalance, 15000);
        expect(stmt.lines.last.note, 'المركز');
      },
    );

    test(
      'resolves unmasked name when one transaction has XXXX/dash and another has real name',
      () {
        final wb = StatementWorkbookResult(
          metadata: const StatementFileMetadata(),
          transactions: [
            RawWalletTransaction(
              debit: 5100,
              credit: 0,
              currency: 'ريال يمني',
              timestamp: DateTime(2026, 7, 22, 16, 5),
              operationRaw: 'تحويل لمحفظة/بنك',
              walletBalanceAfter: 4900,
              referenceNumber: '1',
              descriptionRaw:
                  'تحويل الى (784040308) - (XXXX XXXXXXX ) الى موبايل موني عبر Wenet',
            ),
            RawWalletTransaction(
              debit: 0,
              credit: 5000,
              currency: 'ريال يمني',
              timestamp: DateTime(2026, 7, 24, 19, 2),
              operationRaw: 'تحويل من محفظة/بنك',
              walletBalanceAfter: 5000,
              referenceNumber: '2',
              descriptionRaw:
                  'من المحفظة رقم (784040308) - (-) من موبايل موني عبر Wenet',
            ),
          ],
        );

        final ledger = processor.processWorkbooks([wb]);
        expect(ledger.accounts, hasLength(1));
        expect(ledger.accounts.first.key, 'subscriber:784040308');
        // Falls back to normalizedId when all observed names are masked/dash
        expect(ledger.accounts.first.displayName, '784040308');

        final stmts = ledger.buildStatements();
        expect(stmts.single.transactionCount, 2);
        expect(stmts.single.netBalance, -100);
      },
    );

    test(
      'normalizes currencies, phone/point IDs, avoids float drift, and sorts deterministically',
      () {
        expect(AccountNormalizer.normalizeCurrency('USD'), 'دولار أمريكي');
        expect(AccountNormalizer.normalizeCurrency('دولار'), 'دولار أمريكي');
        expect(AccountNormalizer.normalizeCurrency('ريال يمنى'), 'ريال يمني');
        expect(
          AccountNormalizer.normalizePhoneOrAccountId('٠٧٧٣٩٣٩٢٧٩'),
          '773939279',
        );
        expect(AccountNormalizer.normalizePointId(' ١٢ ٣٤ '), '1234');
        expect(AccountNormalizer.formatAmount(12.75), '12.75');
        expect(AccountNormalizer.formatAmount(10000.0), '10000');

        // Unsorted transactions + classic 0.1 + 0.2 floating-point drift check.
        const acc = AccountIdentity(
          key: 'subscriber:775670062',
          kind: AccountKind.subscriber,
          normalizedId: '775670062',
          displayName: 'احمد',
        );
        final ledger = ProcessedWalletLedger(
          sourceMetadata: const [],
          accounts: const [acc],
          duplicatesSkipped: 0,
          continuityGaps: const [],
          transactions: [
            ParsedWalletTransaction(
              raw: RawWalletTransaction(
                debit: 0,
                credit: 0.2,
                currency: 'دولار أمريكي',
                timestamp: DateTime(2026, 5, 2, 10),
                operationRaw: 'ايداع',
                walletBalanceAfter: 0.3,
                referenceNumber: 'B',
                descriptionRaw: 'ايداع',
              ),
              operationType: OperationType.unknown,
              accountRef: const ExtractedAccountRef(
                kind: AccountKind.subscriber,
                normalizedId: '775670062',
              ),
              metadata: const OperationMetadata(),
            ),
            ParsedWalletTransaction(
              raw: RawWalletTransaction(
                debit: 0,
                credit: 0.1,
                currency: 'دولار أمريكي',
                timestamp: DateTime(2026, 5, 1, 10),
                operationRaw: 'ايداع',
                walletBalanceAfter: 0.1,
                referenceNumber: 'A',
                descriptionRaw: 'ايداع',
              ),
              operationType: OperationType.unknown,
              accountRef: const ExtractedAccountRef(
                kind: AccountKind.subscriber,
                normalizedId: '775670062',
              ),
              metadata: const OperationMetadata(),
            ),
          ],
        );

        final stmt = ledger.buildStatements().single;
        expect(stmt.lines.first.referenceNumber, 'A');
        expect(stmt.lines.last.referenceNumber, 'B');
        expect(stmt.netBalance, 0.3);
        expect(AccountNormalizer.formatAmount(stmt.netBalance), '0.30');
      },
    );

    test(
      'rejects negative debit or credit values in StatementWorkbookReader',
      () {
        const reader = StatementWorkbookReader();
        expect(
          () => reader.readRows([
            [
              'مدين',
              'دائن',
              'العملة',
              'التاريخ',
              'العملية',
              'الرصيد',
              'الرقم المرجعي',
              'البيان',
            ],
            [
              '-500',
              '0',
              'ريال يمني',
              '24/04/2026 (23:09)',
              'تحويل',
              '0',
              'REF1',
              'test',
            ],
          ]),
          throwsA(isA<Exception>()),
        );
      },
    );
  });
}
