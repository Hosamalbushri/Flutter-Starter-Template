import 'dart:typed_data';

import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';

sealed class WalletStatementsEvent {
  const WalletStatementsEvent();
}

final class WalletStatementsLoadRequested extends WalletStatementsEvent {
  const WalletStatementsLoadRequested();
}

final class WalletStatementsNextPageRequested extends WalletStatementsEvent {
  const WalletStatementsNextPageRequested();
}

final class WalletStatementsFilesImported extends WalletStatementsEvent {
  const WalletStatementsFilesImported(this.filesBytes, {this.fileNames});

  final List<Uint8List> filesBytes;
  final List<String>? fileNames;
}

final class WalletStatementsImportCancelled extends WalletStatementsEvent {
  const WalletStatementsImportCancelled();
}

final class WalletStatementsSearchChanged extends WalletStatementsEvent {
  const WalletStatementsSearchChanged(this.query);

  final String query;
}

final class WalletStatementsSearchScopeChanged extends WalletStatementsEvent {
  const WalletStatementsSearchScopeChanged(this.scope);

  final WalletSearchScope scope;
}

final class WalletStatementsFilterChanged extends WalletStatementsEvent {
  const WalletStatementsFilterChanged(this.filter);

  final WalletAccountsFilter filter;
}

final class WalletStatementsCurrencyChanged extends WalletStatementsEvent {
  const WalletStatementsCurrencyChanged(this.currency);

  final String? currency;
}

final class WalletStatementsSortChanged extends WalletStatementsEvent {
  const WalletStatementsSortChanged(this.sort);

  final WalletAccountsSort sort;
}

final class WalletStatementsManualTxAdded extends WalletStatementsEvent {
  const WalletStatementsManualTxAdded({
    required this.accountKind,
    required this.rawNumber,
    this.displayName,
    required this.debit,
    required this.credit,
    required this.currency,
    required this.operationLabel,
    this.note,
    this.timestamp,
  });

  final AccountKind accountKind;
  final String rawNumber;
  final String? displayName;
  final double debit;
  final double credit;
  final String currency;
  final String operationLabel;
  final String? note;
  final DateTime? timestamp;
}

final class WalletStatementsTxReassigned extends WalletStatementsEvent {
  const WalletStatementsTxReassigned({
    required this.deduplicationKeys,
    required this.targetKind,
    required this.targetRawNumber,
    this.targetDisplayName,
  });

  final List<String> deduplicationKeys;
  final AccountKind targetKind;
  final String targetRawNumber;
  final String? targetDisplayName;
}

final class WalletStatementsClearRequested extends WalletStatementsEvent {
  const WalletStatementsClearRequested();
}
