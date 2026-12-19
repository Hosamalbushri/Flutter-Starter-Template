import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

/// Filter tabs for the persisted wallet accounts list.
///
/// Non-nullable so [AppSearchFilterBar] always renders the filter bar
/// (which requires `selectedFilter != null`).
enum WalletAccountsFilter {
  all,
  point,
  subscriber,
  other;

  AccountKind? toAccountKind() => switch (this) {
    WalletAccountsFilter.all => null,
    WalletAccountsFilter.point => AccountKind.point,
    WalletAccountsFilter.subscriber => AccountKind.subscriber,
    WalletAccountsFilter.other => AccountKind.other,
  };
}

/// Sort orders supported by the persisted wallet accounts list.
enum WalletAccountsSort {
  highestVolumeDesc,
  recentFirst,
  nameAsc,
  mostTransactionsDesc,
}

/// Search scope matching `stock_count`'s segmented search strip.
enum WalletSearchScope { all, name, accountId }

/// Error recorded for a single file that could not be parsed during a
/// multi-file import without aborting the remaining valid files.
class WalletImportFileError {
  const WalletImportFileError({required this.fileName, required this.message});

  final String fileName;
  final String message;
}

/// Warning emitted when an imported statement starts after a chronological gap
/// relative to the latest persisted transaction in the ledger.
class WalletImportGapWarning {
  const WalletImportGapWarning({
    required this.fileName,
    required this.previousLastDate,
    required this.incomingStartDate,
    required this.missingDays,
  });

  final String fileName;
  final DateTime previousLastDate;
  final DateTime incomingStartDate;
  final int missingDays;
}

/// Chronological coverage and last-import metadata for the persisted ledger.
class WalletLedgerCoverage {
  const WalletLedgerCoverage({
    this.firstTransactionDate,
    this.lastTransactionDate,
    this.lastImportAt,
    this.lastImportFileName,
    this.lastImportPeriodFrom,
    this.lastImportPeriodTo,
  });

  final DateTime? firstTransactionDate;
  final DateTime? lastTransactionDate;
  final DateTime? lastImportAt;
  final String? lastImportFileName;
  final DateTime? lastImportPeriodFrom;
  final DateTime? lastImportPeriodTo;

  bool get hasData =>
      firstTransactionDate != null || lastTransactionDate != null;
}

/// Summary returned after importing one or more statement Excel files into
/// the persisted local ledger.
class WalletImportSummary {
  const WalletImportSummary({
    required this.filesProcessed,
    required this.newTransactionsCount,
    required this.duplicatesSkippedCount,
    required this.accountsAffectedCount,
    this.failedFiles = const [],
    this.gapWarnings = const [],
  });

  final int filesProcessed;
  final int newTransactionsCount;
  final int duplicatesSkippedCount;
  final int accountsAffectedCount;
  final List<WalletImportFileError> failedFiles;
  final List<WalletImportGapWarning> gapWarnings;
}

/// Paginated snapshot of persisted wallet statements and available currencies.
class WalletLedgerSnapshot {
  const WalletLedgerSnapshot({
    required this.statements,
    required this.currencies,
    required this.totalTransactionsCount,
    required this.totalAccountsCount,
    this.countsByKind = const {},
    this.hasMore = false,
    this.coverage = const WalletLedgerCoverage(),
  });

  final List<AccountStatement> statements;
  final List<String> currencies;
  final int totalTransactionsCount;
  final int totalAccountsCount;
  final Map<AccountKind, int> countsByKind;
  final bool hasMore;
  final WalletLedgerCoverage coverage;
}

/// Domain contract for persisted wallet accounts and transactions.
abstract interface class WalletStatementsRepository {
  /// Returns chronological coverage and last-import metadata for the ledger.
  Future<WalletLedgerCoverage> getCoverage();

  /// Loads a paginated slice of persisted accounts and their statements using
  /// ObjectBox-level search, filtering, and sorting.
  Future<WalletLedgerSnapshot> loadSnapshot({
    AccountKind? kind,
    String? currency,
    String? query,
    WalletSearchScope searchScope = WalletSearchScope.all,
    WalletAccountsSort sort = WalletAccountsSort.highestVolumeDesc,
    int offset = 0,
    int limit = 30,
    StatementPerspective perspective = StatementPerspective.wallet,
  });

  /// Parses [filesBytes], compares against persisted transactions by
  /// `(referenceNumber, currency)`, inserts only new transactions, and
  /// upserts/upgrades counterparty account identities & materialized counters.
  Future<WalletImportSummary> importExcelFiles({
    required List<Uint8List> filesBytes,
    List<String>? fileNames,
    LedgerGroupingOptions groupingOptions = const LedgerGroupingOptions(),
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  });

  /// Adds a manual transaction for an existing or newly created account.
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
  });

  /// Moves one or more existing transactions identified by [deduplicationKeys]
  /// from their current account(s) to a target [AccountKind] + [targetRawNumber]
  /// (creating the target account if needed and removing any empty source
  /// account).
  Future<void> reassignTransactions({
    required List<String> deduplicationKeys,
    required AccountKind targetKind,
    required String targetRawNumber,
    String? targetDisplayName,
  });

  /// Deletes all persisted wallet accounts and transactions.
  Future<void> clearAll();
}
