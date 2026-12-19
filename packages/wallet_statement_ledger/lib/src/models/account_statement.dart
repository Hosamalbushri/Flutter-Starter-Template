import 'package:meta/meta.dart';

import 'extracted_account.dart';
import 'wallet_transaction.dart';

/// Accounting perspective used when computing debit, credit, and running balance
/// on an individual [AccountStatement].
enum StatementPerspective {
  /// Counterparty perspective:
  /// - Credit (`دائن` / له): money received by the wallet FROM the counterparty.
  /// - Debit (`مدين` / عليه): money paid by the wallet TO the counterparty.
  /// - Net balance = `totalCredit - totalDebit`.
  counterparty,

  /// Wallet-owner perspective (mirrors the original Excel columns):
  /// - Debit (`مدين`): money leaving the wallet.
  /// - Credit (`دائن`): money entering the wallet.
  /// - Net balance = `totalCredit - totalDebit`.
  wallet,
}

/// Single line item in an [AccountStatement].
@immutable
class AccountStatementLine {
  const AccountStatementLine({
    required this.timestamp,
    required this.referenceNumber,
    required this.operationType,
    required this.operationLabel,
    required this.debit,
    required this.credit,
    required this.runningBalance,
    required this.currency,
    required this.description,
    this.note,
    this.metadata = const OperationMetadata(),
  });

  final DateTime timestamp;
  final String referenceNumber;
  final OperationType operationType;
  final String operationLabel;
  final double debit;
  final double credit;
  final double runningBalance;
  final String currency;
  final String description;
  final String? note;
  final OperationMetadata metadata;
}

/// Generated statement for a single extracted account in a specific currency.
@immutable
class AccountStatement {
  const AccountStatement({
    required this.account,
    required this.currency,
    required this.perspective,
    required this.openingBalance,
    required this.totalDebit,
    required this.totalCredit,
    required this.netBalance,
    required this.lines,
    this.fromDate,
    this.toDate,
  });

  final AccountIdentity account;
  final String currency;
  final StatementPerspective perspective;
  final double openingBalance;
  final double totalDebit;
  final double totalCredit;
  final double netBalance;
  final List<AccountStatementLine> lines;
  final DateTime? fromDate;
  final DateTime? toDate;

  int get transactionCount => lines.length;
}
