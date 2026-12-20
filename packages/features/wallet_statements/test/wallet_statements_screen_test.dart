import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:excel_plus/excel_plus.dart';
import 'package:feature_wallet_statements/feature_wallet_statements.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import 'support.dart';

class _InMemoryWalletStatementsRepository
    implements WalletStatementsRepository {
  final Map<String, ParsedWalletTransaction> _transactions = {};
  final Map<String, AccountIdentity> _accounts = {};

  @override
  Future<WalletLedgerCoverage> getCoverage() async {
    DateTime? first;
    DateTime? last;
    for (final tx in _transactions.values) {
      final ts = tx.raw.timestamp;
      if (first == null || ts.isBefore(first)) first = ts;
      if (last == null || ts.isAfter(last)) last = ts;
    }
    return WalletLedgerCoverage(
      firstTransactionDate: first,
      lastTransactionDate: last,
    );
  }

  @override
  Future<void> clearAll() async {
    _transactions.clear();
    _accounts.clear();
  }

  @override
  Future<WalletImportSummary> importExcelFiles({
    required List<Uint8List> filesBytes,
    List<String>? fileNames,
    LedgerGroupingOptions groupingOptions = const LedgerGroupingOptions(),
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    final failedFiles = <WalletImportFileError>[];
    var added = 0;
    var skipped = 0;
    final affectedAccounts = <String>{};

    for (var i = 0; i < filesBytes.length; i++) {
      cancellationToken?.throwIfCancelled();
      final fileName = (fileNames != null && i < fileNames.length)
          ? fileNames[i]
          : 'file_${i + 1}';
      onProgress?.call(
        DocumentProgress(
          phase: DocumentPhase.parsing,
          current: i,
          total: filesBytes.length,
          message: fileName,
        ),
      );
      try {
        final processor = WalletLedgerProcessor(
          parser: DescriptionParser(options: groupingOptions),
        );
        final incoming = processor.processExcelFiles([filesBytes[i]]);
        skipped += incoming.duplicatesSkipped;
        for (final tx in incoming.transactions) {
          final key = tx.raw.deduplicationKey;
          if (_transactions.containsKey(key)) {
            skipped++;
            continue;
          }
          _transactions[key] = tx;
          added++;
          affectedAccounts.add(tx.accountRef.canonicalKey);
        }
        for (final acc in incoming.accounts) {
          _accounts[acc.key] = acc;
        }
      } catch (e) {
        failedFiles.add(
          WalletImportFileError(fileName: fileName, message: e.toString()),
        );
      }
    }

    cancellationToken?.throwIfCancelled();
    onProgress?.call(
      DocumentProgress(
        phase: DocumentPhase.committing,
        current: filesBytes.length,
        total: filesBytes.length,
      ),
    );
    onProgress?.call(
      DocumentProgress(
        phase: DocumentPhase.completed,
        current: filesBytes.length,
        total: filesBytes.length,
      ),
    );

    return WalletImportSummary(
      filesProcessed: filesBytes.length,
      newTransactionsCount: added,
      duplicatesSkippedCount: skipped,
      accountsAffectedCount: affectedAccounts.length,
      failedFiles: failedFiles,
    );
  }

  @override
  Future<WalletLedgerSnapshot> loadSnapshot({
    AccountKind? kind,
    String? currency,
    String? query,
    WalletSearchScope searchScope = WalletSearchScope.all,
    WalletAccountsSort sort = WalletAccountsSort.highestVolumeDesc,
    int offset = 0,
    int limit = 30,
    StatementPerspective perspective = StatementPerspective.wallet,
  }) async {
    final ledger = ProcessedWalletLedger(
      sourceMetadata: const [],
      transactions: _transactions.values.toList()
        ..sort((a, b) => a.raw.timestamp.compareTo(b.raw.timestamp)),
      accounts: _accounts.values.toList(),
      duplicatesSkipped: 0,
      continuityGaps: const [],
    );

    var statements = ledger.buildStatements(
      perspective: perspective,
      kinds: kind == null ? null : {kind},
      currency: currency,
    );

    if (query != null && query.trim().isNotEmpty) {
      final q = AccountNormalizer.normalizeArabicText(query);
      statements = statements
          .where(
            (s) =>
                s.account.normalizedId.contains(q) ||
                AccountNormalizer.normalizeArabicText(
                  s.account.displayName,
                ).contains(q),
          )
          .toList();
    }

    switch (sort) {
      case WalletAccountsSort.highestVolumeDesc:
        statements.sort(
          (a, b) => (b.totalDebit + b.totalCredit).compareTo(
            a.totalDebit + a.totalCredit,
          ),
        );
      case WalletAccountsSort.recentFirst:
        statements.sort((a, b) {
          final aLast = a.lines.isEmpty ? DateTime(0) : a.lines.last.timestamp;
          final bLast = b.lines.isEmpty ? DateTime(0) : b.lines.last.timestamp;
          return bLast.compareTo(aLast);
        });
      case WalletAccountsSort.nameAsc:
        statements.sort(
          (a, b) => a.account.displayName.compareTo(b.account.displayName),
        );
      case WalletAccountsSort.mostTransactionsDesc:
        statements.sort(
          (a, b) => b.transactionCount.compareTo(a.transactionCount),
        );
    }

    final paged = offset >= statements.length
        ? const <AccountStatement>[]
        : statements.sublist(
            offset,
            (offset + limit) > statements.length
                ? statements.length
                : (offset + limit),
          );

    return WalletLedgerSnapshot(
      statements: paged,
      currencies: ledger.currencies,
      totalTransactionsCount: _transactions.length,
      totalAccountsCount: _accounts.length,
      hasMore: offset + paged.length < statements.length,
    );
  }

  @override
  Future<void> addManualTransaction({
    required AccountKind accountKind,
    required String rawNumber,
    String? displayName,
    required double debit,
    required double credit,
    required String currency,
    required String operationLabel,
    String? note,
    DateTime? timestamp,
  }) async {
    final normalizedId = accountKind == AccountKind.subscriber
        ? AccountNormalizer.normalizePhoneOrAccountId(rawNumber)
        : rawNumber.trim();
    final key = '${accountKind.name}:$normalizedId';
    final effectiveName = (displayName?.trim().isNotEmpty ?? false)
        ? displayName!.trim()
        : normalizedId;
    final account = AccountIdentity(
      key: key,
      kind: accountKind,
      normalizedId: normalizedId,
      displayName: effectiveName,
      observedNames: [effectiveName],
    );
    _accounts[key] = account;

    final now = timestamp ?? DateTime.now();
    final ref = 'MANUAL-${now.microsecondsSinceEpoch}';
    final raw = RawWalletTransaction(
      debit: debit,
      credit: credit,
      currency: currency,
      timestamp: now,
      operationRaw: operationLabel,
      walletBalanceAfter: 0,
      referenceNumber: ref,
      descriptionRaw: note?.trim().isNotEmpty == true
          ? note!.trim()
          : operationLabel,
    );
    _transactions[raw.deduplicationKey] = ParsedWalletTransaction(
      raw: raw,
      operationType: OperationType.unknown,
      accountRef: ExtractedAccountRef(
        kind: accountKind,
        normalizedId: normalizedId,
        rawName: effectiveName,
      ),
      metadata: OperationMetadata(
        note: note?.trim().isNotEmpty == true ? note!.trim() : null,
      ),
    );
  }

  @override
  Future<void> reassignTransactions({
    required List<String> deduplicationKeys,
    required AccountKind targetKind,
    required String targetRawNumber,
    String? targetDisplayName,
  }) async {
    final normalizedId = targetKind == AccountKind.subscriber
        ? AccountNormalizer.normalizePhoneOrAccountId(targetRawNumber)
        : targetRawNumber.trim();
    final targetKey = '${targetKind.name}:$normalizedId';
    final effectiveName = (targetDisplayName?.trim().isNotEmpty ?? false)
        ? targetDisplayName!.trim()
        : _accounts[targetKey]?.displayName ?? normalizedId;
    final targetAccount = AccountIdentity(
      key: targetKey,
      kind: targetKind,
      normalizedId: normalizedId,
      displayName: effectiveName,
      observedNames: [effectiveName],
    );
    final oldKeys = <String>{};
    var anyMoved = false;
    for (final dedupKey in deduplicationKeys) {
      final existing = _transactions[dedupKey];
      if (existing == null || existing.accountRef.canonicalKey == targetKey) {
        continue;
      }
      oldKeys.add(existing.accountRef.canonicalKey);
      _transactions[dedupKey] = ParsedWalletTransaction(
        raw: existing.raw,
        operationType: existing.operationType,
        accountRef: ExtractedAccountRef(
          kind: targetKind,
          normalizedId: normalizedId,
          rawName: effectiveName,
        ),
        metadata: existing.metadata,
      );
      anyMoved = true;
    }
    if (!anyMoved) return;
    _accounts[targetKey] = targetAccount;

    for (final oldKey in oldKeys) {
      final oldStillHasTx = _transactions.values.any(
        (tx) => tx.accountRef.canonicalKey == oldKey,
      );
      if (!oldStillHasTx) {
        _accounts.remove(oldKey);
      }
    }
  }
}

Uint8List _sampleStatementBytes({required bool includeExtraTx}) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet()!;
  excel.rename(defaultSheet, 'Transactions');
  final sheet = excel['Transactions'];

  sheet.appendRow([TextCellValue('اسم العميل: حسام حازم علي مصلح البشاري')]);
  sheet.appendRow([
    TextCellValue(
      'عمليات بين تاريخين 21-04-2026 - 22-06-2026 / رقم الحساب: 773939279',
    ),
  ]);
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
  sheet.appendRow([
    TextCellValue('0'),
    TextCellValue('10,000'),
    TextCellValue('ريال يمني'),
    TextCellValue('24/04/2026 (23:09)'),
    TextCellValue('تحويل مشترك'),
    TextCellValue('10,025'),
    TextCellValue('17772828867905'),
    TextCellValue('من حساب احمد نصر احمد الظاهري - 775670062'),
  ]);
  sheet.appendRow([
    TextCellValue('2,000'),
    TextCellValue('0'),
    TextCellValue('ريال يمني'),
    TextCellValue('25/04/2026 (13:07)'),
    TextCellValue('تحويل مشترك'),
    TextCellValue('8,025'),
    TextCellValue('17773336428858'),
    TextCellValue('الى حساب امين عبدالله علي الزوار - 777013656'),
  ]);
  if (includeExtraTx) {
    sheet.appendRow([
      TextCellValue('0'),
      TextCellValue('5,000'),
      TextCellValue('ريال يمني'),
      TextCellValue('26/04/2026 (10:00)'),
      TextCellValue('تحويل مشترك'),
      TextCellValue('13,025'),
      TextCellValue('17774000000001'),
      TextCellValue('من حساب احمد نصر احمد الظاهري - 775670062'),
    ]);
  }

  return Uint8List.fromList(excel.encode()!);
}

void main() {
  group('WalletStatementsBloc & WalletStatementsScreen', () {
    test('deduplicates overlapping imports against persisted ledger', () async {
      final repo = _InMemoryWalletStatementsRepository();
      final first = await repo.importExcelFiles(
        filesBytes: [_sampleStatementBytes(includeExtraTx: false)],
      );
      expect(first.newTransactionsCount, 2);
      expect(first.duplicatesSkippedCount, 0);

      final second = await repo.importExcelFiles(
        filesBytes: [_sampleStatementBytes(includeExtraTx: true)],
      );
      expect(second.newTransactionsCount, 1);
      expect(second.duplicatesSkippedCount, 2);

      final snapshot = await repo.loadSnapshot();
      expect(snapshot.totalTransactionsCount, 3);
      expect(snapshot.totalAccountsCount, 2);
    });

    testWidgets('loads persisted accounts and navigates to statement details', (
      tester,
    ) async {
      expect(testUser.id, isNotEmpty);

      final repo = _InMemoryWalletStatementsRepository();
      await repo.importExcelFiles(
        filesBytes: [_sampleStatementBytes(includeExtraTx: false)],
      );

      final bloc = WalletStatementsBloc(
        ListWalletStatementsUseCase(repo),
        ImportWalletFilesUseCase(repo),
        ClearWalletLedgerUseCase(repo),
        const ExportAccountStatementUseCase(),
        AddManualTransactionUseCase(repo),
        ReassignTransactionUseCase(repo),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WalletStatementsScreen(bloc: bloc),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('كل الأنواع'), findsWidgets);
      expect(find.text('مشترك'), findsWidgets);
      expect(find.text('احمد نصر احمد الظاهري'), findsOneWidget);
      expect(find.text('امين عبدالله علي الزوار'), findsOneWidget);

      await tester.tap(find.text('احمد نصر احمد الظاهري'));
      await tester.pumpAndSettle();

      expect(find.text('إجمالي الدائن'), findsOneWidget);
      expect(find.text('10000'), findsWidgets);
    });

    test(
      'adds manual tx and reassigns tx while deleting empty source',
      () async {
        final repo = _InMemoryWalletStatementsRepository();
        await repo.importExcelFiles(
          filesBytes: [_sampleStatementBytes(includeExtraTx: false)],
        );

        final bloc = WalletStatementsBloc(
          ListWalletStatementsUseCase(repo),
          ImportWalletFilesUseCase(repo),
          ClearWalletLedgerUseCase(repo),
          const ExportAccountStatementUseCase(),
          AddManualTransactionUseCase(repo),
          ReassignTransactionUseCase(repo),
        );

        bloc.add(
          const WalletStatementsManualTxAdded(
            accountKind: AccountKind.point,
            rawNumber: '551122',
            displayName: 'نقطة السلام',
            debit: 1500,
            credit: 0,
            currency: 'ريال يمني',
            operationLabel: 'توريد يدوي',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        var snapshot = await repo.loadSnapshot();
        expect(snapshot.totalAccountsCount, 3);
        expect(snapshot.totalTransactionsCount, 3);

        // Reassign the only tx of امين (777013656) to point 551122.
        bloc.add(
          const WalletStatementsTxReassigned(
            deduplicationKeys: ['17773336428858::ريال يمني'],
            targetKind: AccountKind.point,
            targetRawNumber: '551122',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        snapshot = await repo.loadSnapshot();
        // Empty source account (777013656) should have been deleted.
        expect(snapshot.totalAccountsCount, 2);
        expect(
          snapshot.statements.any((s) => s.account.normalizedId == '777013656'),
          isFalse,
        );

        // Re-importing the original Excel file should skip the moved tx.
        final reimport = await repo.importExcelFiles(
          filesBytes: [_sampleStatementBytes(includeExtraTx: false)],
        );
        expect(reimport.newTransactionsCount, 0);
        expect(reimport.duplicatesSkippedCount, 2);

        await bloc.close();
      },
    );

    testWidgets(
      'groups multi-currency account into one card and switches currency inside detail',
      (tester) async {
        final repo = _InMemoryWalletStatementsRepository();
        await repo.addManualTransaction(
          accountKind: AccountKind.subscriber,
          rawNumber: '775670062',
          displayName: 'احمد الظاهري',
          debit: 0,
          credit: 5000,
          currency: 'ريال يمني',
          operationLabel: 'إيداع يمني',
        );
        await repo.addManualTransaction(
          accountKind: AccountKind.subscriber,
          rawNumber: '775670062',
          displayName: 'احمد الظاهري',
          debit: 0,
          credit: 200,
          currency: 'ريال سعودي',
          operationLabel: 'إيداع سعودي',
        );

        final bloc = WalletStatementsBloc(
          ListWalletStatementsUseCase(repo),
          ImportWalletFilesUseCase(repo),
          ClearWalletLedgerUseCase(repo),
          const ExportAccountStatementUseCase(),
          AddManualTransactionUseCase(repo),
          ReassignTransactionUseCase(repo),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WalletStatementsScreen(bloc: bloc),
          ),
        );
        await tester.pumpAndSettle();

        // Account should appear only ONCE in the main list.
        expect(find.text('احمد الظاهري'), findsOneWidget);
        expect(find.text('2 عملات'), findsOneWidget);

        await tester.tap(find.text('احمد الظاهري'));
        await tester.pumpAndSettle();

        // Inside detail screen, both currency chips are shown and switchable.
        expect(find.text('ريال يمني'), findsWidgets);
        expect(find.text('ريال سعودي'), findsWidgets);
        expect(find.text('5000'), findsWidgets);

        await tester.tap(find.widgetWithText(ChoiceChip, 'ريال سعودي'));
        await tester.pumpAndSettle();
        expect(find.text('200'), findsWidgets);
      },
    );

    test(
      'emits progress phases, supports cancellation, and isolates bad files',
      () async {
        final repo = _InMemoryWalletStatementsRepository();
        final phases = <DocumentPhase>[];

        final summary = await repo.importExcelFiles(
          filesBytes: [
            _sampleStatementBytes(includeExtraTx: false),
            Uint8List.fromList([1, 2, 3, 4]), // corrupted file
          ],
          fileNames: ['good.xlsx', 'corrupted.xlsx'],
          onProgress: (p) => phases.add(p.phase),
        );

        expect(summary.newTransactionsCount, 2);
        expect(summary.failedFiles.length, 1);
        expect(summary.failedFiles.first.fileName, 'corrupted.xlsx');
        expect(
          phases,
          containsAllInOrder([
            DocumentPhase.parsing,
            DocumentPhase.committing,
            DocumentPhase.completed,
          ]),
        );

        final token = CancellationToken()..cancel('user aborted');
        await expectLater(
          () => repo.importExcelFiles(
            filesBytes: [_sampleStatementBytes(includeExtraTx: true)],
            cancellationToken: token,
          ),
          throwsA(isA<DocumentCancellationFailure>()),
        );
      },
    );

    testWidgets(
      'WalletImportScreen displays background task summary via WalletImportTaskManager',
      (tester) async {
        final repo = _InMemoryWalletStatementsRepository();
        final useCase = ImportWalletFilesUseCase(repo);
        WalletImportTaskManager.instance.clear();

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WalletImportScreen(importUseCase: useCase),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('استيراد كشوفات المحافظ'), findsWidgets);
        expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
        expect(find.text('XLSX • XLS'), findsOneWidget);

        var completedCalled = false;
        await WalletImportTaskManager.instance.startImport(
          useCase: useCase,
          filesBytes: [_sampleStatementBytes(includeExtraTx: false)],
          fileNames: ['sample.xlsx'],
          onCompleted: () => completedCalled = true,
        );
        await tester.pumpAndSettle();

        expect(completedCalled, isTrue);
        expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);
        expect(find.text('2'), findsWidgets);

        WalletImportTaskManager.instance.clear();
      },
    );
  });
}
