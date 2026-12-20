import 'package:document_engine/document_engine.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';

part 'wallet_statements_state.freezed.dart';

sealed class WalletStatementsEffect {
  const WalletStatementsEffect(this.id);

  final int id;
}

final class WalletStatementsImportedEffect extends WalletStatementsEffect {
  const WalletStatementsImportedEffect(super.id, this.summary);

  final WalletImportSummary summary;
}

final class WalletStatementsManualTxSavedEffect extends WalletStatementsEffect {
  const WalletStatementsManualTxSavedEffect(super.id);
}

final class WalletStatementsTxReassignedEffect extends WalletStatementsEffect {
  const WalletStatementsTxReassignedEffect(super.id);
}

final class WalletStatementsImportCancelledEffect
    extends WalletStatementsEffect {
  const WalletStatementsImportCancelledEffect(super.id);
}

final class WalletStatementsErrorEffect extends WalletStatementsEffect {
  const WalletStatementsErrorEffect(super.id, this.message);

  final String message;
}

@freezed
sealed class WalletStatementsState with _$WalletStatementsState {
  const WalletStatementsState._();

  const factory WalletStatementsState.initial() = WalletStatementsInitial;

  const factory WalletStatementsState.loading() = WalletStatementsLoading;

  const factory WalletStatementsState.loaded({
    required WalletLedgerSnapshot snapshot,
    @Default('') String searchQuery,
    @Default(WalletSearchScope.all) WalletSearchScope searchScope,
    @Default(WalletAccountsFilter.all) WalletAccountsFilter selectedFilter,
    String? selectedCurrency,
    @Default(WalletAccountsSort.highestVolumeDesc)
    WalletAccountsSort selectedSort,
    @Default(LedgerGroupingOptions()) LedgerGroupingOptions groupingOptions,
    @Default(false) bool isImporting,
    DocumentProgress? importProgress,
    @Default(false) bool isLoadingMore,
    @Default(false) bool isQuerying,
    WalletStatementsEffect? effect,
  }) = WalletStatementsLoaded;

  const factory WalletStatementsState.error(String message) =
      WalletStatementsError;
}
