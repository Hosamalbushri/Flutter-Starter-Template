import 'dart:convert';

import 'package:database/database.dart';
import 'package:injectable/injectable.dart' hide Order;
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';

/// ObjectBox-backed local store for persisted wallet accounts and transactions.
abstract interface class WalletStatementsLocalDataSource {
  Future<({List<WalletAccountEntity> accounts, bool hasMore})>
  listAccountsPage({
    String query = '',
    WalletSearchScope searchScope = WalletSearchScope.all,
    AccountKind? kind,
    WalletAccountsSort sort = WalletAccountsSort.highestVolumeDesc,
    int offset = 0,
    int limit = 30,
  });

  Future<int> countAllAccounts();
  Future<int> countAllTransactions();
  Future<Map<AccountKind, int>> countAccountsByKind();
  Future<List<String>> listDistinctCurrencies();

  Future<List<WalletTransactionEntity>> listTransactionsForAccounts(
    List<String> accountKeys, {
    String? currency,
  });

  Future<Set<String>> findExistingDeduplicationKeys(List<String> keys);
  Future<WalletTransactionEntity?> findTransactionByDedupKey(
    String deduplicationKey,
  );
  Future<List<WalletTransactionEntity>> listTransactionsForAccount(
    String accountKey,
  );
  Future<void> deleteAccountById(int id);
  Future<WalletAccountEntity?> findAccountByNumber({
    required AccountKind kind,
    required String normalizedId,
  });
  Future<Map<String, WalletAccountEntity>> findAccountsByKeys(
    List<String> accountKeys,
  );
  Future<void> putAccounts(List<WalletAccountEntity> accounts);
  Future<void> putTransactions(List<WalletTransactionEntity> transactions);
  Future<WalletLedgerCoverage> getCoverage();
  Future<void> saveLastImportMetadata({
    required DateTime importedAt,
    String? fileName,
    DateTime? periodFrom,
    DateTime? periodTo,
  });
  Future<void> clearAll();
}

@LazySingleton(as: WalletStatementsLocalDataSource)
class ObjectBoxWalletStatementsDataSource
    implements WalletStatementsLocalDataSource {
  ObjectBoxWalletStatementsDataSource(Store store)
    : _accountBox = store.box<WalletAccountEntity>(),
      _txBox = store.box<WalletTransactionEntity>(),
      _settingsBox = store.box<PackageSettingsEntity>();

  static const _importMetaPackageId = 'wallet_statements_import_meta';

  final Box<WalletAccountEntity> _accountBox;
  final Box<WalletTransactionEntity> _txBox;
  final Box<PackageSettingsEntity> _settingsBox;

  static List<String> _kindNamesFor(AccountKind kind) => switch (kind) {
    AccountKind.point => const ['point', 'merchantPoint', 'cashAgent'],
    AccountKind.subscriber => const [
      'subscriber',
      'externalWallet',
      'billSubscriber',
    ],
    AccountKind.other => const [
      'other',
      'depositor',
      'remittanceSender',
      'billService',
      'internalFx',
      'unclassified',
    ],
  };

  @override
  Future<({List<WalletAccountEntity> accounts, bool hasMore})>
  listAccountsPage({
    String query = '',
    WalletSearchScope searchScope = WalletSearchScope.all,
    AccountKind? kind,
    WalletAccountsSort sort = WalletAccountsSort.highestVolumeDesc,
    int offset = 0,
    int limit = 30,
  }) async {
    Condition<WalletAccountEntity>? condition;

    if (kind != null) {
      condition = WalletAccountEntity_.kindName.oneOf(_kindNamesFor(kind));
    }

    final trimmed = query.trim();
    if (trimmed.isNotEmpty) {
      final qNorm = AccountNormalizer.normalizeArabicText(trimmed);
      final qDigits = AccountNormalizer.normalizePhoneOrAccountId(trimmed);
      final searchCond = switch (searchScope) {
        WalletSearchScope.all =>
          WalletAccountEntity_.displayNameNormalized
              .contains(qNorm)
              .or(WalletAccountEntity_.normalizedId.contains(qDigits))
              .or(WalletAccountEntity_.observedNamesJson.contains(trimmed)),
        WalletSearchScope.name =>
          WalletAccountEntity_.displayNameNormalized
              .contains(qNorm)
              .or(WalletAccountEntity_.observedNamesJson.contains(trimmed)),
        WalletSearchScope.accountId =>
          WalletAccountEntity_.normalizedId.contains(qDigits),
      };
      condition = condition == null ? searchCond : condition.and(searchCond);
    }

    final builder = _accountBox.query(condition);
    switch (sort) {
      case WalletAccountsSort.highestVolumeDesc:
        builder
          ..order(WalletAccountEntity_.totalVolume, flags: Order.descending)
          ..order(WalletAccountEntity_.displayName);
      case WalletAccountsSort.recentFirst:
        builder.order(
          WalletAccountEntity_.lastTransactionAt,
          flags: Order.descending,
        );
      case WalletAccountsSort.nameAsc:
        builder.order(WalletAccountEntity_.displayNameNormalized);
      case WalletAccountsSort.mostTransactionsDesc:
        builder
          ..order(
            WalletAccountEntity_.transactionCount,
            flags: Order.descending,
          )
          ..order(WalletAccountEntity_.totalVolume, flags: Order.descending);
    }

    final built = builder.build();
    try {
      built
        ..offset = offset
        ..limit = limit + 1;
      final fetched = await built.findAsync();
      final hasMore = fetched.length > limit;
      final items = hasMore ? fetched.sublist(0, limit) : fetched;
      return (accounts: items, hasMore: hasMore);
    } finally {
      built.close();
    }
  }

  @override
  Future<int> countAllAccounts() async => _accountBox.count();

  @override
  Future<int> countAllTransactions() async => _txBox.count();

  @override
  Future<Map<AccountKind, int>> countAccountsByKind() async {
    final counts = <AccountKind, int>{};
    for (final kind in AccountKind.values) {
      final q = _accountBox
          .query(WalletAccountEntity_.kindName.oneOf(_kindNamesFor(kind)))
          .build();
      try {
        final c = q.count();
        if (c > 0) counts[kind] = c;
      } finally {
        q.close();
      }
    }
    return counts;
  }

  @override
  Future<List<String>> listDistinctCurrencies() async {
    final query = _txBox.query().build();
    try {
      final property = query.property(WalletTransactionEntity_.currency)
        ..distinct = true;
      final list = property.find()..sort();
      return list;
    } finally {
      query.close();
    }
  }

  @override
  Future<List<WalletTransactionEntity>> listTransactionsForAccounts(
    List<String> accountKeys, {
    String? currency,
  }) async {
    if (accountKeys.isEmpty) return const [];
    final results = <WalletTransactionEntity>[];
    const chunkSize = 500;
    for (var i = 0; i < accountKeys.length; i += chunkSize) {
      final chunk = accountKeys.sublist(
        i,
        i + chunkSize > accountKeys.length ? accountKeys.length : i + chunkSize,
      );
      var cond = WalletTransactionEntity_.accountKey.oneOf(chunk);
      if (currency != null) {
        cond = cond.and(WalletTransactionEntity_.currency.equals(currency));
      }
      final query = _txBox
          .query(cond)
          .order(WalletTransactionEntity_.timestamp)
          .order(WalletTransactionEntity_.referenceNumber)
          .build();
      try {
        results.addAll(await query.findAsync());
      } finally {
        query.close();
      }
    }
    return results;
  }

  @override
  Future<Set<String>> findExistingDeduplicationKeys(List<String> keys) async {
    if (keys.isEmpty) return const {};
    final existing = <String>{};
    const chunkSize = 500;
    for (var i = 0; i < keys.length; i += chunkSize) {
      final chunk = keys.sublist(
        i,
        i + chunkSize > keys.length ? keys.length : i + chunkSize,
      );
      final query = _txBox
          .query(WalletTransactionEntity_.deduplicationKey.oneOf(chunk))
          .build();
      try {
        final found = await query.findAsync();
        for (final tx in found) {
          existing.add(tx.deduplicationKey);
        }
      } finally {
        query.close();
      }
    }
    return existing;
  }

  @override
  Future<WalletAccountEntity?> findAccountByNumber({
    required AccountKind kind,
    required String normalizedId,
  }) async {
    final query = _accountBox
        .query(
          WalletAccountEntity_.normalizedId
              .equals(normalizedId)
              .and(WalletAccountEntity_.kindName.oneOf(_kindNamesFor(kind))),
        )
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<Map<String, WalletAccountEntity>> findAccountsByKeys(
    List<String> accountKeys,
  ) async {
    if (accountKeys.isEmpty) return const {};
    final map = <String, WalletAccountEntity>{};
    const chunkSize = 500;
    for (var i = 0; i < accountKeys.length; i += chunkSize) {
      final chunk = accountKeys.sublist(
        i,
        i + chunkSize > accountKeys.length ? accountKeys.length : i + chunkSize,
      );
      final query = _accountBox
          .query(WalletAccountEntity_.accountKey.oneOf(chunk))
          .build();
      try {
        final found = await query.findAsync();
        for (final acc in found) {
          map[acc.accountKey] = acc;
        }
      } finally {
        query.close();
      }
    }
    return map;
  }

  @override
  Future<WalletTransactionEntity?> findTransactionByDedupKey(
    String deduplicationKey,
  ) async {
    final query = _txBox
        .query(
          WalletTransactionEntity_.deduplicationKey.equals(deduplicationKey),
        )
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<List<WalletTransactionEntity>> listTransactionsForAccount(
    String accountKey,
  ) async {
    final query = _txBox
        .query(WalletTransactionEntity_.accountKey.equals(accountKey))
        .order(WalletTransactionEntity_.timestamp)
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<void> deleteAccountById(int id) async {
    await _accountBox.removeAsync(id);
  }

  @override
  Future<void> putAccounts(List<WalletAccountEntity> accounts) async {
    if (accounts.isEmpty) return;
    await _accountBox.putManyAsync(accounts);
  }

  @override
  Future<void> putTransactions(
    List<WalletTransactionEntity> transactions,
  ) async {
    if (transactions.isEmpty) return;
    await _txBox.putManyAsync(transactions);
  }

  @override
  Future<WalletLedgerCoverage> getCoverage() async {
    final firstQuery = _txBox
        .query()
        .order(WalletTransactionEntity_.timestamp)
        .build();
    final lastQuery = _txBox
        .query()
        .order(WalletTransactionEntity_.timestamp, flags: Order.descending)
        .build();
    final metaQuery = _settingsBox
        .query(PackageSettingsEntity_.packageId.equals(_importMetaPackageId))
        .build();
    try {
      final firstTx = await firstQuery.findFirstAsync();
      final lastTx = await lastQuery.findFirstAsync();
      final metaRow = await metaQuery.findFirstAsync();

      DateTime? lastImportAt;
      String? lastImportFileName;
      DateTime? lastImportPeriodFrom;
      DateTime? lastImportPeriodTo;

      if (metaRow != null && metaRow.payloadJson.isNotEmpty) {
        final decoded = jsonDecode(metaRow.payloadJson);
        if (decoded is Map<String, dynamic>) {
          lastImportAt = _tryParseIso(decoded['lastImportAt']);
          lastImportFileName = decoded['lastImportFileName'] as String?;
          lastImportPeriodFrom = _tryParseIso(decoded['lastImportPeriodFrom']);
          lastImportPeriodTo = _tryParseIso(decoded['lastImportPeriodTo']);
        }
      }

      return WalletLedgerCoverage(
        firstTransactionDate: firstTx?.timestamp,
        lastTransactionDate: lastTx?.timestamp,
        lastImportAt: lastImportAt,
        lastImportFileName: lastImportFileName,
        lastImportPeriodFrom: lastImportPeriodFrom,
        lastImportPeriodTo: lastImportPeriodTo,
      );
    } finally {
      firstQuery.close();
      lastQuery.close();
      metaQuery.close();
    }
  }

  DateTime? _tryParseIso(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  @override
  Future<void> saveLastImportMetadata({
    required DateTime importedAt,
    String? fileName,
    DateTime? periodFrom,
    DateTime? periodTo,
  }) async {
    final query = _settingsBox
        .query(PackageSettingsEntity_.packageId.equals(_importMetaPackageId))
        .build();
    PackageSettingsEntity? existing;
    try {
      existing = await query.findFirstAsync();
    } finally {
      query.close();
    }

    final payload = jsonEncode({
      'lastImportAt': importedAt.toIso8601String(),
      if (fileName != null) 'lastImportFileName': fileName,
      if (periodFrom != null)
        'lastImportPeriodFrom': periodFrom.toIso8601String(),
      if (periodTo != null) 'lastImportPeriodTo': periodTo.toIso8601String(),
    });

    final now = DateTime.now();
    final entity =
        existing ??
        PackageSettingsEntity(
          uuid: _importMetaPackageId,
          packageId: _importMetaPackageId,
          createdAt: now,
          updatedAt: now,
        );
    entity
      ..payloadJson = payload
      ..updatedAt = now;
    await _settingsBox.putAsync(entity);
  }

  @override
  Future<void> clearAll() async {
    await _txBox.removeAllAsync();
    await _accountBox.removeAllAsync();
    final metaQuery = _settingsBox
        .query(PackageSettingsEntity_.packageId.equals(_importMetaPackageId))
        .build();
    try {
      final metaRow = await metaQuery.findFirstAsync();
      if (metaRow != null) {
        await _settingsBox.removeAsync(metaRow.id);
      }
    } finally {
      metaQuery.close();
    }
  }
}
