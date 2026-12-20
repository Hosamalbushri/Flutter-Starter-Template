import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../models/account_statement.dart';
import '../models/extracted_account.dart';
import '../models/statement_metadata.dart';
import '../models/wallet_transaction.dart';
import '../normalizer/account_normalizer.dart';
import '../parser/description_parser.dart';
import '../parser/statement_workbook_reader.dart';

/// Represents a detected gap in the wallet's running balance between two
/// consecutive transactions of the same currency.
@immutable
class BalanceContinuityGap {
  const BalanceContinuityGap({
    required this.currency,
    required this.previousReference,
    required this.currentReference,
    required this.expectedPreviousBalance,
    required this.actualPreviousBalance,
    required this.timestamp,
  });

  final String currency;
  final String previousReference;
  final String currentReference;
  final double expectedPreviousBalance;
  final double actualPreviousBalance;
  final DateTime timestamp;
}

/// Complete processed ledger across one or more merged statement files.
@immutable
class ProcessedWalletLedger {
  const ProcessedWalletLedger({
    required this.sourceMetadata,
    required this.transactions,
    required this.accounts,
    required this.duplicatesSkipped,
    required this.continuityGaps,
  });

  final List<StatementFileMetadata> sourceMetadata;
  final List<ParsedWalletTransaction> transactions;
  final List<AccountIdentity> accounts;
  final int duplicatesSkipped;
  final List<BalanceContinuityGap> continuityGaps;

  /// Distinct currencies present in the merged ledger.
  List<String> get currencies =>
      transactions.map((t) => t.raw.currency).toSet().toList()..sort();

  /// Generates an [AccountStatement] for every `(account, currency)` pair,
  /// optionally filtered by [accountKey], [kinds], [currency], [fromDate], and [toDate].
  List<AccountStatement> buildStatements({
    StatementPerspective perspective = StatementPerspective.wallet,
    String? accountKey,
    Set<AccountKind>? kinds,
    String? currency,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final accountMap = {for (final a in accounts) a.key: a};

    // Group parsed transactions by (canonicalKey, currency).
    final grouped = <(String, String), List<ParsedWalletTransaction>>{};
    for (final tx in transactions) {
      final key = tx.accountRef.canonicalKey;
      final txCurrency = tx.raw.currency;
      if (accountKey != null && key != accountKey) continue;
      if (kinds != null && !kinds.contains(tx.accountRef.kind)) continue;
      if (currency != null && txCurrency != currency) continue;

      grouped.putIfAbsent((key, txCurrency), () => []).add(tx);
    }

    final statements = <AccountStatement>[];
    for (final entry in grouped.entries) {
      final (key, txCurrency) = entry.key;
      final account = accountMap[key]!;
      final allLines = List<ParsedWalletTransaction>.of(entry.value)
        ..sort((a, b) {
          final cmp = a.raw.timestamp.compareTo(b.raw.timestamp);
          if (cmp != 0) return cmp;
          return a.raw.referenceNumber.compareTo(b.raw.referenceNumber);
        });

      var openingMinor = 0;
      final lines = <AccountStatementLine>[];
      var runningMinor = 0;
      var totalDebitMinor = 0;
      var totalCreditMinor = 0;

      for (final tx in allLines) {
        final (debit, credit) = _resolveAmounts(tx.raw, perspective);
        final debitMinor = _toMinorUnits(debit);
        final creditMinor = _toMinorUnits(credit);
        final deltaMinor = creditMinor - debitMinor;

        if (fromDate != null && tx.raw.timestamp.isBefore(fromDate)) {
          openingMinor += deltaMinor;
          runningMinor = openingMinor;
          continue;
        }
        if (toDate != null && tx.raw.timestamp.isAfter(toDate)) {
          continue;
        }

        runningMinor += deltaMinor;
        totalDebitMinor += debitMinor;
        totalCreditMinor += creditMinor;

        lines.add(
          AccountStatementLine(
            timestamp: tx.raw.timestamp,
            referenceNumber: tx.raw.referenceNumber,
            operationType: tx.operationType,
            operationLabel: tx.raw.operationRaw,
            debit: _fromMinorUnits(debitMinor),
            credit: _fromMinorUnits(creditMinor),
            runningBalance: _fromMinorUnits(runningMinor),
            currency: txCurrency,
            description: tx.raw.descriptionRaw,
            note: tx.metadata.note,
            metadata: tx.metadata,
          ),
        );
      }

      if (lines.isEmpty && openingMinor == 0) continue;

      statements.add(
        AccountStatement(
          account: account,
          currency: txCurrency,
          perspective: perspective,
          openingBalance: _fromMinorUnits(openingMinor),
          totalDebit: _fromMinorUnits(totalDebitMinor),
          totalCredit: _fromMinorUnits(totalCreditMinor),
          netBalance: _fromMinorUnits(
            openingMinor + totalCreditMinor - totalDebitMinor,
          ),
          lines: lines,
          fromDate:
              fromDate ?? (lines.isNotEmpty ? lines.first.timestamp : null),
          toDate: toDate ?? (lines.isNotEmpty ? lines.last.timestamp : null),
        ),
      );
    }

    // Sort statements by highest total volume (credit + debit) descending.
    statements.sort((a, b) {
      final cmp = (b.totalCredit + b.totalDebit).compareTo(
        a.totalCredit + a.totalDebit,
      );
      if (cmp != 0) return cmp;
      final keyCmp = a.account.key.compareTo(b.account.key);
      if (keyCmp != 0) return keyCmp;
      return a.currency.compareTo(b.currency);
    });
    return statements;
  }

  static int _toMinorUnits(double amount) => (amount * 100).round();

  static double _fromMinorUnits(int minorUnits) => minorUnits / 100.0;

  /// Searches accounts by normalized ID or observed display name.
  List<AccountIdentity> searchAccounts(String query) {
    final normalizedQuery = AccountNormalizer.normalizeArabicText(query);
    if (normalizedQuery.isEmpty) return accounts;

    return accounts.where((account) {
      if (account.normalizedId.contains(normalizedQuery)) return true;
      if (AccountNormalizer.normalizeArabicText(
        account.displayName,
      ).contains(normalizedQuery)) {
        return true;
      }
      return account.observedNames.any(
        (n) =>
            AccountNormalizer.normalizeArabicText(n).contains(normalizedQuery),
      );
    }).toList();
  }

  (double, double) _resolveAmounts(
    RawWalletTransaction raw,
    StatementPerspective perspective,
  ) {
    // Both perspectives use debit = money out of wallet, credit = money into wallet,
    // or in counterparty perspective:
    // - When wallet receives (raw.credit > 0), counterparty gave us (credit).
    // - When wallet pays (raw.debit > 0), counterparty received from us (debit).
    // Keeping debit/credit aligned makes netBalance = credit - debit intuitive:
    // positive = net received from counterparty, negative = net paid to counterparty.
    return switch (perspective) {
      StatementPerspective.wallet => (raw.debit, raw.credit),
      StatementPerspective.counterparty => (raw.debit, raw.credit),
    };
  }
}

/// Orchestrates reading, deduplicating, parsing, and account resolution
/// across one or more Excel wallet statement files.
class WalletLedgerProcessor {
  const WalletLedgerProcessor({
    this.reader = const StatementWorkbookReader(),
    this.parser = const DescriptionParser(),
  });

  final StatementWorkbookReader reader;
  final DescriptionParser parser;

  /// Reads and merges multiple `.xlsx` files into a single [ProcessedWalletLedger].
  ProcessedWalletLedger processExcelFiles(List<Uint8List> excelFilesBytes) {
    final workbooks = excelFilesBytes.map(reader.readBytes).toList();
    return processWorkbooks(workbooks);
  }

  /// Merges pre-decoded [StatementWorkbookResult]s into a [ProcessedWalletLedger].
  ProcessedWalletLedger processWorkbooks(
    List<StatementWorkbookResult> workbooks,
  ) {
    final seen = <String, RawWalletTransaction>{};
    var duplicatesSkipped = 0;

    for (final wb in workbooks) {
      for (final tx in wb.transactions) {
        final key = tx.deduplicationKey;
        if (seen.containsKey(key)) {
          duplicatesSkipped++;
          continue;
        }
        seen[key] = tx;
      }
    }

    final deduped = seen.values.toList()
      ..sort((a, b) {
        final cmp = a.timestamp.compareTo(b.timestamp);
        if (cmp != 0) return cmp;
        return a.referenceNumber.compareTo(b.referenceNumber);
      });

    final continuityGaps = _detectContinuityGaps(deduped);
    final parsed = deduped.map(parser.parse).toList();
    final accounts = _resolveAccounts(parsed);

    return ProcessedWalletLedger(
      sourceMetadata: workbooks.map((w) => w.metadata).toList(),
      transactions: parsed,
      accounts: accounts,
      duplicatesSkipped: duplicatesSkipped,
      continuityGaps: continuityGaps,
    );
  }

  List<BalanceContinuityGap> _detectContinuityGaps(
    List<RawWalletTransaction> sorted,
  ) {
    final gaps = <BalanceContinuityGap>[];
    final lastByCurrency = <String, RawWalletTransaction>{};

    for (final tx in sorted) {
      final prev = lastByCurrency[tx.currency];
      if (prev != null) {
        final impliedPrevBalance = tx.walletBalanceAfter - tx.credit + tx.debit;
        if ((impliedPrevBalance - prev.walletBalanceAfter).abs() > 0.001) {
          gaps.add(
            BalanceContinuityGap(
              currency: tx.currency,
              previousReference: prev.referenceNumber,
              currentReference: tx.referenceNumber,
              expectedPreviousBalance: impliedPrevBalance,
              actualPreviousBalance: prev.walletBalanceAfter,
              timestamp: tx.timestamp,
            ),
          );
        }
      }
      lastByCurrency[tx.currency] = tx;
    }
    return gaps;
  }

  List<AccountIdentity> _resolveAccounts(List<ParsedWalletTransaction> parsed) {
    final refsByKey = <String, List<ExtractedAccountRef>>{};
    for (final tx in parsed) {
      refsByKey
          .putIfAbsent(tx.accountRef.canonicalKey, () => [])
          .add(tx.accountRef);
    }

    final accounts = <AccountIdentity>[];
    for (final entry in refsByKey.entries) {
      final refs = entry.value;
      final first = refs.first;

      final observedNames = <String>[];
      String? bestName;

      for (final ref in refs) {
        final name = ref.rawName?.trim();
        if (name != null && name.isNotEmpty && !observedNames.contains(name)) {
          observedNames.add(name);
        }
        if (!ref.isNameMasked && name != null && name.isNotEmpty) {
          if (bestName == null || name.length > bestName.length) {
            bestName = name;
          }
        }
      }

      accounts.add(
        AccountIdentity(
          key: entry.key,
          kind: first.kind,
          normalizedId: first.normalizedId,
          displayName: bestName ?? first.normalizedId,
          provider: first.provider,
          observedNames: List.unmodifiable(observedNames),
        ),
      );
    }

    accounts.sort((a, b) => a.displayName.compareTo(b.displayName));
    return accounts;
  }
}
