import 'package:database/database.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';
import '../local/wallet_statements_entity_mapper.dart';
import '../local/wallet_statements_local_data_source.dart';

@LazySingleton(as: WalletStatementsRepository)
class WalletStatementsRepositoryImpl implements WalletStatementsRepository {
  WalletStatementsRepositoryImpl(this._local, this._atomic);

  final WalletStatementsLocalDataSource _local;
  final AtomicWriteCoordinator _atomic;
  int _manualSequence = 0;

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
    final page = await _local.listAccountsPage(
      query: query ?? '',
      searchScope: searchScope,
      kind: kind,
      sort: sort,
      offset: offset,
      limit: limit,
    );

    final accounts = page.accounts
        .map(WalletStatementsEntityMapper.accountFromEntity)
        .toList();
    final accountMap = {for (final a in accounts) a.key: a};
    final accountKeys = accounts.map((a) => a.key).toList();

    final txEntities = await _local.listTransactionsForAccounts(
      accountKeys,
      currency: currency,
    );
    final currencies = await _local.listDistinctCurrencies();
    final totalAccounts = await _local.countAllAccounts();
    final totalTransactions = await _local.countAllTransactions();
    final countsByKind = await _local.countAccountsByKind();
    final coverage = await _local.getCoverage();

    final parsedTransactions = <ParsedWalletTransaction>[];
    for (final txEntity in txEntities) {
      final account = accountMap[txEntity.accountKey];
      if (account == null) continue;
      parsedTransactions.add(
        WalletStatementsEntityMapper.transactionFromEntity(txEntity, account),
      );
    }

    final ledger = ProcessedWalletLedger(
      sourceMetadata: const [],
      transactions: parsedTransactions,
      accounts: accounts,
      duplicatesSkipped: 0,
      continuityGaps: const [],
    );

    final builtStatements = ledger.buildStatements(
      perspective: perspective,
      kinds: kind == null ? null : {kind},
      currency: currency,
    );

    // Preserve the native ObjectBox sort order of the fetched accounts page.
    final orderIndex = {
      for (var i = 0; i < accounts.length; i++) accounts[i].key: i,
    };
    builtStatements.sort((a, b) {
      final idxA = orderIndex[a.account.key] ?? 0;
      final idxB = orderIndex[b.account.key] ?? 0;
      return idxA.compareTo(idxB);
    });

    return WalletLedgerSnapshot(
      statements: builtStatements,
      currencies: currencies,
      totalTransactionsCount: totalTransactions,
      totalAccountsCount: totalAccounts,
      countsByKind: countsByKind,
      hasMore: page.hasMore,
      coverage: coverage,
    );
  }

  @override
  Future<WalletLedgerCoverage> getCoverage() => _local.getCoverage();

  @override
  Future<WalletImportSummary> importExcelFiles({
    required List<Uint8List> filesBytes,
    List<String>? fileNames,
    LedgerGroupingOptions groupingOptions = const LedgerGroupingOptions(),
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    final existingCoverage = await _local.getCoverage();
    final existingLastDate = existingCoverage.lastTransactionDate;

    final allIncomingTransactions = <ParsedWalletTransaction>[];
    final seenBatchKeys = <String>{};
    final incomingAccountsByKey = <String, AccountIdentity>{};
    final failedFiles = <WalletImportFileError>[];
    final gapWarnings = <WalletImportGapWarning>[];
    var duplicatesSkipped = 0;
    String? lastSuccessfulFileName;
    DateTime? batchMinDate;
    DateTime? batchMaxDate;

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

      final bytes = filesBytes[i];
      try {
        final fileLedger = await compute(_parseSingleExcelFileTopLevel, (
          bytes,
          groupingOptions,
        ));

        lastSuccessfulFileName = fileName;
        final fileMeta = fileLedger.sourceMetadata.isNotEmpty
            ? fileLedger.sourceMetadata.first
            : null;
        DateTime? fileMinTx;
        DateTime? fileMaxTx;
        for (final tx in fileLedger.transactions) {
          final ts = tx.raw.timestamp;
          if (fileMinTx == null || ts.isBefore(fileMinTx)) fileMinTx = ts;
          if (fileMaxTx == null || ts.isAfter(fileMaxTx)) fileMaxTx = ts;
        }
        final fileStart = fileMeta?.fromDate ?? fileMinTx;
        final fileEnd = fileMeta?.toDate ?? fileMaxTx;
        if (fileStart != null &&
            (batchMinDate == null || fileStart.isBefore(batchMinDate))) {
          batchMinDate = fileStart;
        }
        if (fileEnd != null &&
            (batchMaxDate == null || fileEnd.isAfter(batchMaxDate))) {
          batchMaxDate = fileEnd;
        }
        if (existingLastDate != null && fileStart != null) {
          final prevDay = DateTime(
            existingLastDate.year,
            existingLastDate.month,
            existingLastDate.day,
          );
          final incomingDay = DateTime(
            fileStart.year,
            fileStart.month,
            fileStart.day,
          );
          final diffDays = incomingDay.difference(prevDay).inDays;
          if (diffDays > 1) {
            gapWarnings.add(
              WalletImportGapWarning(
                fileName: fileName,
                previousLastDate: existingLastDate,
                incomingStartDate: fileStart,
                missingDays: diffDays - 1,
              ),
            );
          }
        }

        duplicatesSkipped += fileLedger.duplicatesSkipped;
        for (final tx in fileLedger.transactions) {
          if (!seenBatchKeys.add(tx.raw.deduplicationKey)) {
            duplicatesSkipped++;
            continue;
          }
          allIncomingTransactions.add(tx);
        }
        for (final acc in fileLedger.accounts) {
          final prev = incomingAccountsByKey[acc.key];
          if (prev == null) {
            incomingAccountsByKey[acc.key] = acc;
          } else {
            final mergedNames = <String>{
              ...prev.observedNames,
              ...acc.observedNames,
            }.toList();
            incomingAccountsByKey[acc.key] = AccountIdentity(
              key: prev.key,
              kind: prev.kind,
              normalizedId: prev.normalizedId,
              displayName: _pickBetterDisplayName(
                existing: prev.displayName,
                incoming: acc.displayName,
                normalizedId: prev.normalizedId,
              ),
              provider: prev.provider ?? acc.provider,
              observedNames: mergedNames,
            );
          }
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

    final incomingAccounts = incomingAccountsByKey.values.toList();
    var newTxCount = 0;
    var accountsAffected = 0;

    if (allIncomingTransactions.isNotEmpty) {
      await _atomic.run(() async {
        final incomingKeys = allIncomingTransactions
            .map((t) => t.raw.deduplicationKey)
            .toList();
        final existingKeys = await _local.findExistingDeduplicationKeys(
          incomingKeys,
        );

        final newTransactions = <WalletTransactionEntity>[];
        final newCountByAccount = <String, int>{};
        final newVolumeByAccount = <String, double>{};
        final latestTxAtByAccount = <String, DateTime>{};

        for (final tx in allIncomingTransactions) {
          if (existingKeys.contains(tx.raw.deduplicationKey)) {
            duplicatesSkipped++;
            continue;
          }
          newTransactions.add(
            WalletStatementsEntityMapper.transactionToEntity(tx),
          );
          final key = tx.accountRef.canonicalKey;
          newCountByAccount[key] = (newCountByAccount[key] ?? 0) + 1;
          newVolumeByAccount[key] =
              (newVolumeByAccount[key] ?? 0) + tx.raw.debit + tx.raw.credit;
          final prevLatest = latestTxAtByAccount[key];
          if (prevLatest == null || tx.raw.timestamp.isAfter(prevLatest)) {
            latestTxAtByAccount[key] = tx.raw.timestamp;
          }
        }
        newTxCount = newTransactions.length;

        final accountKeys = incomingAccounts.map((a) => a.key).toList();
        final existingAccounts = Map<String, WalletAccountEntity>.of(
          await _local.findAccountsByKeys(accountKeys),
        );
        final resolvedKeyAlias = <String, String>{};

        final accountsToPutByKey = <String, WalletAccountEntity>{};
        for (final incoming in incomingAccounts) {
          var existingEntity = existingAccounts[incoming.key];
          existingEntity ??= await _local.findAccountByNumber(
            kind: incoming.kind,
            normalizedId: incoming.normalizedId,
          );
          final resolvedKey = existingEntity?.accountKey ?? incoming.key;
          if (resolvedKey != incoming.key) {
            resolvedKeyAlias[incoming.key] = resolvedKey;
          }
          final addedCount = newCountByAccount[incoming.key] ?? 0;
          final addedVolume = newVolumeByAccount[incoming.key] ?? 0;
          final addedLatest = latestTxAtByAccount[incoming.key];

          final baseEntity = accountsToPutByKey[resolvedKey] ?? existingEntity;

          if (baseEntity == null) {
            accountsToPutByKey[resolvedKey] =
                WalletStatementsEntityMapper.accountToEntity(
                  incoming,
                  transactionCount: addedCount,
                  totalVolume: addedVolume,
                  lastTransactionAt: addedLatest,
                );
            continue;
          }

          final existing = WalletStatementsEntityMapper.accountFromEntity(
            baseEntity,
          );
          final mergedNames = <String>{
            ...existing.observedNames,
            ...incoming.observedNames,
          }.toList();

          final bestDisplayName = _pickBetterDisplayName(
            existing: existing.displayName,
            incoming: incoming.displayName,
            normalizedId: existing.normalizedId,
          );

          final mergedLatest =
              addedLatest != null &&
                  addedLatest.isAfter(baseEntity.lastTransactionAt.toLocal())
              ? addedLatest
              : baseEntity.lastTransactionAt.toLocal();

          final merged = AccountIdentity(
            key: existing.key,
            kind: existing.kind,
            normalizedId: existing.normalizedId,
            displayName: bestDisplayName,
            provider: existing.provider ?? incoming.provider,
            observedNames: mergedNames,
          );
          accountsToPutByKey[resolvedKey] =
              WalletStatementsEntityMapper.accountToEntity(
                merged,
                existingId: baseEntity.id,
                transactionCount: baseEntity.transactionCount + addedCount,
                totalVolume: baseEntity.totalVolume + addedVolume,
                lastTransactionAt: mergedLatest,
              );
        }
        final accountsToPut = accountsToPutByKey.values.toList();
        accountsAffected = accountsToPut.length;

        if (resolvedKeyAlias.isNotEmpty) {
          for (final tx in newTransactions) {
            tx.accountKey = resolvedKeyAlias[tx.accountKey] ?? tx.accountKey;
          }
        }

        await _local.putAccounts(accountsToPut);
        await _local.putTransactions(newTransactions);
      });
    }

    if (lastSuccessfulFileName != null) {
      await _local.saveLastImportMetadata(
        importedAt: DateTime.now(),
        fileName: lastSuccessfulFileName,
        periodFrom: batchMinDate,
        periodTo: batchMaxDate,
      );
    }

    onProgress?.call(
      DocumentProgress(
        phase: DocumentPhase.completed,
        current: filesBytes.length,
        total: filesBytes.length,
      ),
    );

    return WalletImportSummary(
      filesProcessed: filesBytes.length,
      newTransactionsCount: newTxCount,
      duplicatesSkippedCount: duplicatesSkipped,
      accountsAffectedCount: accountsAffected,
      failedFiles: failedFiles,
      gapWarnings: gapWarnings,
    );
  }

  @override
  Future<void> clearAll() => _atomic.run(_local.clearAll);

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
    if (!debit.isFinite ||
        !credit.isFinite ||
        debit < 0 ||
        credit < 0 ||
        (debit == 0 && credit == 0)) {
      throw ArgumentError('Manual transaction amounts must be positive.');
    }
    final normalizedId = switch (accountKind) {
      AccountKind.subscriber => AccountNormalizer.normalizePhoneOrAccountId(
        rawNumber,
      ),
      AccountKind.point => AccountNormalizer.normalizePointId(rawNumber),
      AccountKind.other => rawNumber.trim(),
    };
    final normalizedCurrency = AccountNormalizer.normalizeCurrency(currency);
    final effectiveCurrency = normalizedCurrency.isEmpty
        ? 'ريال يمني'
        : normalizedCurrency;
    final effectiveTime = timestamp ?? DateTime.now();
    final ref =
        'MANUAL-${effectiveTime.microsecondsSinceEpoch}-${_manualSequence++}';
    final cleanName = AccountNormalizer.cleanDisplayName(displayName ?? '');

    await _atomic.run(() async {
      var targetEntity = await _local.findAccountByNumber(
        kind: accountKind,
        normalizedId: normalizedId,
      );

      final String targetKey;
      if (targetEntity == null) {
        targetKey = '${accountKind.name}:$normalizedId';
        final identity = AccountIdentity(
          key: targetKey,
          kind: accountKind,
          normalizedId: normalizedId,
          displayName: cleanName.isNotEmpty ? cleanName : normalizedId,
          observedNames: cleanName.isNotEmpty ? [cleanName] : const [],
        );
        targetEntity = WalletStatementsEntityMapper.accountToEntity(
          identity,
          transactionCount: 1,
          totalVolume: debit + credit,
          lastTransactionAt: effectiveTime,
        );
      } else {
        targetKey = targetEntity.accountKey;
        final existing = WalletStatementsEntityMapper.accountFromEntity(
          targetEntity,
        );
        final mergedNames = <String>{
          ...existing.observedNames,
          if (cleanName.isNotEmpty) cleanName,
        }.toList();
        final bestName = cleanName.isNotEmpty
            ? _pickBetterDisplayName(
                existing: existing.displayName,
                incoming: cleanName,
                normalizedId: existing.normalizedId,
              )
            : existing.displayName;
        final mergedLatest =
            effectiveTime.isAfter(targetEntity.lastTransactionAt.toLocal())
            ? effectiveTime
            : targetEntity.lastTransactionAt.toLocal();

        targetEntity = WalletStatementsEntityMapper.accountToEntity(
          AccountIdentity(
            key: existing.key,
            kind: existing.kind,
            normalizedId: existing.normalizedId,
            displayName: bestName,
            provider: existing.provider,
            observedNames: mergedNames,
          ),
          existingId: targetEntity.id,
          transactionCount: targetEntity.transactionCount + 1,
          totalVolume: targetEntity.totalVolume + debit + credit,
          lastTransactionAt: mergedLatest,
        );
      }

      final txEntity = WalletTransactionEntity(
        deduplicationKey: '$ref::$effectiveCurrency',
        accountKey: targetKey,
        currency: effectiveCurrency,
        timestamp: effectiveTime.toUtc(),
        debit: debit,
        credit: credit,
        walletBalanceAfter: 0,
        operationRaw: operationLabel,
        operationTypeCode: OperationType.unknown.index,
        referenceNumber: ref,
        descriptionRaw: note?.trim().isNotEmpty == true
            ? note!.trim()
            : operationLabel,
        note: note?.trim().isNotEmpty == true ? note!.trim() : null,
      );

      await _local.putAccounts([targetEntity]);
      await _local.putTransactions([txEntity]);
    });
  }

  @override
  Future<void> reassignTransactions({
    required List<String> deduplicationKeys,
    required AccountKind targetKind,
    required String targetRawNumber,
    String? targetDisplayName,
  }) async {
    if (deduplicationKeys.isEmpty) return;

    final normalizedId = switch (targetKind) {
      AccountKind.subscriber => AccountNormalizer.normalizePhoneOrAccountId(
        targetRawNumber,
      ),
      AccountKind.point => AccountNormalizer.normalizePointId(targetRawNumber),
      AccountKind.other => targetRawNumber.trim(),
    };
    final cleanName = AccountNormalizer.cleanDisplayName(
      targetDisplayName ?? '',
    );

    await _atomic.run(() async {
      var targetEntity = await _local.findAccountByNumber(
        kind: targetKind,
        normalizedId: normalizedId,
      );
      final targetKey =
          targetEntity?.accountKey ?? '${targetKind.name}:$normalizedId';

      final movedEntities = <WalletTransactionEntity>[];
      final oldAccountKeys = <String>{};
      var addedVolume = 0.0;
      DateTime? latestMovedAt;

      for (final dedupKey in deduplicationKeys) {
        final txEntity = await _local.findTransactionByDedupKey(dedupKey);
        if (txEntity == null || txEntity.accountKey == targetKey) continue;

        oldAccountKeys.add(txEntity.accountKey);
        addedVolume += txEntity.debit + txEntity.credit;
        final txTime = txEntity.timestamp.toLocal();
        if (latestMovedAt == null || txTime.isAfter(latestMovedAt)) {
          latestMovedAt = txTime;
        }
        txEntity.accountKey = targetKey;
        movedEntities.add(txEntity);
      }

      if (movedEntities.isEmpty) return;
      final effectiveLatest = latestMovedAt!;

      if (targetEntity == null) {
        final identity = AccountIdentity(
          key: targetKey,
          kind: targetKind,
          normalizedId: normalizedId,
          displayName: cleanName.isNotEmpty ? cleanName : normalizedId,
          observedNames: cleanName.isNotEmpty ? [cleanName] : const [],
        );
        targetEntity = WalletStatementsEntityMapper.accountToEntity(
          identity,
          transactionCount: movedEntities.length,
          totalVolume: addedVolume,
          lastTransactionAt: effectiveLatest,
        );
      } else {
        final existing = WalletStatementsEntityMapper.accountFromEntity(
          targetEntity,
        );
        final mergedNames = <String>{
          ...existing.observedNames,
          if (cleanName.isNotEmpty) cleanName,
        }.toList();
        final bestName = cleanName.isNotEmpty
            ? _pickBetterDisplayName(
                existing: existing.displayName,
                incoming: cleanName,
                normalizedId: existing.normalizedId,
              )
            : existing.displayName;
        final mergedLatest =
            effectiveLatest.isAfter(targetEntity.lastTransactionAt.toLocal())
            ? effectiveLatest
            : targetEntity.lastTransactionAt.toLocal();

        targetEntity = WalletStatementsEntityMapper.accountToEntity(
          AccountIdentity(
            key: existing.key,
            kind: existing.kind,
            normalizedId: existing.normalizedId,
            displayName: bestName,
            provider: existing.provider,
            observedNames: mergedNames,
          ),
          existingId: targetEntity.id,
          transactionCount:
              targetEntity.transactionCount + movedEntities.length,
          totalVolume: targetEntity.totalVolume + addedVolume,
          lastTransactionAt: mergedLatest,
        );
      }

      await _local.putAccounts([targetEntity]);
      await _local.putTransactions(movedEntities);

      // Recalculate or delete each touched source account if empty.
      final oldAccountsMap = await _local.findAccountsByKeys(
        oldAccountKeys.toList(),
      );
      final updatedOldAccounts = <WalletAccountEntity>[];
      for (final oldKey in oldAccountKeys) {
        final oldAccount = oldAccountsMap[oldKey];
        if (oldAccount == null) continue;
        final remaining = await _local.listTransactionsForAccount(oldKey);
        if (remaining.isEmpty) {
          await _local.deleteAccountById(oldAccount.id);
        } else {
          var remainingVol = 0.0;
          var latestRemaining = DateTime.fromMillisecondsSinceEpoch(0);
          for (final r in remaining) {
            remainingVol += r.debit + r.credit;
            final t = r.timestamp.toLocal();
            if (t.isAfter(latestRemaining)) {
              latestRemaining = t;
            }
          }
          final oldIdentity = WalletStatementsEntityMapper.accountFromEntity(
            oldAccount,
          );
          updatedOldAccounts.add(
            WalletStatementsEntityMapper.accountToEntity(
              oldIdentity,
              existingId: oldAccount.id,
              transactionCount: remaining.length,
              totalVolume: remainingVol,
              lastTransactionAt: latestRemaining,
            ),
          );
        }
      }
      if (updatedOldAccounts.isNotEmpty) {
        await _local.putAccounts(updatedOldAccounts);
      }
    });
  }

  String _pickBetterDisplayName({
    required String existing,
    required String incoming,
    required String normalizedId,
  }) {
    final existingIsFallback =
        existing == normalizedId ||
        AccountNormalizer.isMaskedOrEmptyName(existing);
    final incomingIsMasked =
        incoming == normalizedId ||
        AccountNormalizer.isMaskedOrEmptyName(incoming);

    if (existingIsFallback && !incomingIsMasked) return incoming;
    if (!incomingIsMasked && incoming.length > existing.length) {
      return incoming;
    }
    return existing;
  }
}

/// Top-level tear-off for `compute` so no enclosing instance (`this`, ObjectBox
/// store, or `AtomicWriteCoordinator`) can ever be captured in an isolate closure.
ProcessedWalletLedger _parseSingleExcelFileTopLevel(
  (Uint8List, LedgerGroupingOptions) args,
) {
  final (bytes, groupingOptions) = args;
  return WalletLedgerProcessor(
    parser: DescriptionParser(options: groupingOptions),
  ).processExcelFiles([bytes]);
}
