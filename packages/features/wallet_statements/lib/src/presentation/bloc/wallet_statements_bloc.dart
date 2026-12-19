import 'dart:typed_data';

import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';
import '../../domain/usecases/add_manual_transaction_usecase.dart';
import '../../domain/usecases/clear_wallet_ledger_usecase.dart';
import '../../domain/usecases/export_account_statement_usecase.dart';
import '../../domain/usecases/import_wallet_files_usecase.dart';
import '../../domain/usecases/list_wallet_statements_usecase.dart';
import '../../domain/usecases/reassign_transaction_usecase.dart';
import 'wallet_statements_event.dart';
import 'wallet_statements_state.dart';

@injectable
class WalletStatementsBloc
    extends Bloc<WalletStatementsEvent, WalletStatementsState> {
  WalletStatementsBloc(
    this._listStatements,
    this._importFiles,
    this._clearLedger,
    this._exportStatement,
    this._addManualTx,
    this._reassignTx,
  ) : super(const WalletStatementsState.initial()) {
    on<WalletStatementsLoadRequested>(_onLoad, transformer: restartable());
    on<WalletStatementsNextPageRequested>(
      _onNextPage,
      transformer: droppable(),
    );
    on<WalletStatementsFilesImported>(_onImport, transformer: sequential());
    on<WalletStatementsImportCancelled>(_onImportCancelled);
    on<WalletStatementsSearchChanged>(
      _onSearchChanged,
      transformer: restartable(),
    );
    on<WalletStatementsSearchScopeChanged>(
      _onSearchScopeChanged,
      transformer: restartable(),
    );
    on<WalletStatementsFilterChanged>(
      _onFilterChanged,
      transformer: restartable(),
    );
    on<WalletStatementsCurrencyChanged>(
      _onCurrencyChanged,
      transformer: restartable(),
    );
    on<WalletStatementsSortChanged>(_onSortChanged, transformer: restartable());
    on<WalletStatementsManualTxAdded>(
      _onManualTxAdded,
      transformer: sequential(),
    );
    on<WalletStatementsTxReassigned>(
      _onTxReassigned,
      transformer: sequential(),
    );
    on<WalletStatementsClearRequested>(_onClear, transformer: sequential());
  }

  static const int pageSize = 30;

  final ListWalletStatementsUseCase _listStatements;
  final ImportWalletFilesUseCase _importFiles;
  final ClearWalletLedgerUseCase _clearLedger;
  final ExportAccountStatementUseCase _exportStatement;
  final AddManualTransactionUseCase _addManualTx;
  final ReassignTransactionUseCase _reassignTx;

  int _effectCounter = 0;
  int _queryEpoch = 0;
  int _loadResetEpoch = 0;
  String _pendingQuery = '';

  int _nextEffectId() => ++_effectCounter;

  /// Searches persisted accounts for picker sheets (manual entry / reassignment).
  Future<List<AccountStatement>> searchCandidateAccounts(String query) async {
    final result = await _listStatements(
      ListWalletStatementsParams(
        query: query,
        sort: WalletAccountsSort.recentFirst,
        limit: 25,
      ),
    );
    return switch (result) {
      Ok(:final value) => value.statements,
      Err() => const [],
    };
  }

  Future<void> _onLoad(
    WalletStatementsLoadRequested event,
    Emitter<WalletStatementsState> emit,
  ) async {
    _loadResetEpoch++;
    _pendingQuery = '';
    emit(const WalletStatementsState.loading());
    await _reloadSnapshot(emit, queryEpoch: ++_queryEpoch);
  }

  Future<void> _onNextPage(
    WalletStatementsNextPageRequested event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    if (current is! WalletStatementsLoaded ||
        !current.snapshot.hasMore ||
        current.isLoadingMore) {
      return;
    }

    final queryEpoch = _queryEpoch;
    emit(current.copyWith(isLoadingMore: true, effect: null));

    final result = await _listStatements(
      ListWalletStatementsParams(
        kind: current.selectedFilter.toAccountKind(),
        currency: current.selectedCurrency,
        query: current.searchQuery,
        searchScope: current.searchScope,
        sort: current.selectedSort,
        offset: current.snapshot.statements.length,
        limit: pageSize,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    if (latest is! WalletStatementsLoaded) return;
    if (_queryEpoch != queryEpoch) {
      emit(latest.copyWith(isLoadingMore: false, effect: null));
      return;
    }

    switch (result) {
      case Ok(:final value):
        final mergedSnapshot = WalletLedgerSnapshot(
          statements: [...latest.snapshot.statements, ...value.statements],
          currencies: value.currencies,
          totalTransactionsCount: value.totalTransactionsCount,
          totalAccountsCount: value.totalAccountsCount,
          countsByKind: value.countsByKind,
          hasMore: value.hasMore,
        );
        emit(
          latest.copyWith(
            snapshot: mergedSnapshot,
            isLoadingMore: false,
            effect: null,
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            isLoadingMore: false,
            effect: WalletStatementsErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }

  Future<void> _onImport(
    WalletStatementsFilesImported event,
    Emitter<WalletStatementsState> emit,
  ) async {
    if (event.filesBytes.isEmpty) return;

    final current = state;
    final groupingOptions = switch (current) {
      WalletStatementsLoaded(:final groupingOptions) => groupingOptions,
      _ => const LedgerGroupingOptions(),
    };

    final token = CancellationToken();
    _activeImportCancellation = token;

    if (current is WalletStatementsLoaded) {
      emit(
        current.copyWith(
          isImporting: true,
          importProgress: DocumentProgress(
            phase: DocumentPhase.reading,
            current: 0,
            total: event.filesBytes.length,
          ),
          effect: null,
        ),
      );
    } else {
      emit(const WalletStatementsState.loading());
    }

    final Result<WalletImportSummary> importResult;
    try {
      importResult = await _importFiles(
        ImportWalletFilesParams(
          filesBytes: event.filesBytes,
          fileNames: event.fileNames,
          groupingOptions: groupingOptions,
          cancellationToken: token,
          onProgress: (progress) {
            if (emit.isDone) return;
            final latest = state;
            if (latest is WalletStatementsLoaded) {
              emit(
                latest.copyWith(
                  isImporting: true,
                  importProgress: progress,
                  effect: null,
                ),
              );
            }
          },
        ),
      );
    } finally {
      if (identical(_activeImportCancellation, token)) {
        _activeImportCancellation = null;
      }
    }

    switch (importResult) {
      case Ok(:final value):
        await _reloadSnapshot(
          emit,
          queryEpoch: ++_queryEpoch,
          searchQuery: current is WalletStatementsLoaded
              ? current.searchQuery
              : '',
          searchScope: current is WalletStatementsLoaded
              ? current.searchScope
              : WalletSearchScope.all,
          selectedFilter: current is WalletStatementsLoaded
              ? current.selectedFilter
              : WalletAccountsFilter.all,
          selectedCurrency: current is WalletStatementsLoaded
              ? current.selectedCurrency
              : null,
          selectedSort: current is WalletStatementsLoaded
              ? current.selectedSort
              : WalletAccountsSort.highestVolumeDesc,
          effect: WalletStatementsImportedEffect(_nextEffectId(), value),
        );
      case Err(:final failure):
        if (token.isCancelled) {
          if (current is WalletStatementsLoaded) {
            emit(
              current.copyWith(
                isImporting: false,
                importProgress: null,
                effect: WalletStatementsImportCancelledEffect(_nextEffectId()),
              ),
            );
          } else {
            await _reloadSnapshot(
              emit,
              queryEpoch: ++_queryEpoch,
              effect: WalletStatementsImportCancelledEffect(_nextEffectId()),
            );
          }
          return;
        }
        if (current is WalletStatementsLoaded) {
          emit(
            current.copyWith(
              isImporting: false,
              importProgress: null,
              effect: WalletStatementsErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else {
          emit(WalletStatementsState.error(failure.message));
        }
    }
  }

  CancellationToken? _activeImportCancellation;

  void _onImportCancelled(
    WalletStatementsImportCancelled event,
    Emitter<WalletStatementsState> emit,
  ) {
    _activeImportCancellation?.cancel();
  }

  @override
  Future<void> close() {
    _activeImportCancellation?.cancel();
    return super.close();
  }

  Future<void> _onManualTxAdded(
    WalletStatementsManualTxAdded event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    final result = await _addManualTx(
      AddManualTransactionParams(
        accountKind: event.accountKind,
        rawNumber: event.rawNumber,
        displayName: event.displayName,
        debit: event.debit,
        credit: event.credit,
        currency: event.currency,
        operationLabel: event.operationLabel,
        note: event.note,
        timestamp: event.timestamp,
      ),
    );
    switch (result) {
      case Ok():
        await _reloadSnapshot(
          emit,
          queryEpoch: ++_queryEpoch,
          searchQuery: current is WalletStatementsLoaded
              ? current.searchQuery
              : '',
          searchScope: current is WalletStatementsLoaded
              ? current.searchScope
              : WalletSearchScope.all,
          selectedFilter: current is WalletStatementsLoaded
              ? current.selectedFilter
              : WalletAccountsFilter.all,
          selectedCurrency: current is WalletStatementsLoaded
              ? current.selectedCurrency
              : null,
          selectedSort: current is WalletStatementsLoaded
              ? current.selectedSort
              : WalletAccountsSort.highestVolumeDesc,
          effect: WalletStatementsManualTxSavedEffect(_nextEffectId()),
        );
      case Err(:final failure):
        if (current is WalletStatementsLoaded) {
          emit(
            current.copyWith(
              effect: WalletStatementsErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else {
          emit(WalletStatementsState.error(failure.message));
        }
    }
  }

  Future<void> _onTxReassigned(
    WalletStatementsTxReassigned event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    final result = await _reassignTx(
      ReassignTransactionParams(
        deduplicationKeys: event.deduplicationKeys,
        targetKind: event.targetKind,
        targetRawNumber: event.targetRawNumber,
        targetDisplayName: event.targetDisplayName,
      ),
    );
    switch (result) {
      case Ok():
        await _reloadSnapshot(
          emit,
          queryEpoch: ++_queryEpoch,
          searchQuery: current is WalletStatementsLoaded
              ? current.searchQuery
              : '',
          searchScope: current is WalletStatementsLoaded
              ? current.searchScope
              : WalletSearchScope.all,
          selectedFilter: current is WalletStatementsLoaded
              ? current.selectedFilter
              : WalletAccountsFilter.all,
          selectedCurrency: current is WalletStatementsLoaded
              ? current.selectedCurrency
              : null,
          selectedSort: current is WalletStatementsLoaded
              ? current.selectedSort
              : WalletAccountsSort.highestVolumeDesc,
          effect: WalletStatementsTxReassignedEffect(_nextEffectId()),
        );
      case Err(:final failure):
        if (current is WalletStatementsLoaded) {
          emit(
            current.copyWith(
              effect: WalletStatementsErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else {
          emit(WalletStatementsState.error(failure.message));
        }
    }
  }

  Future<void> _onSearchChanged(
    WalletStatementsSearchChanged event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    if (current is! WalletStatementsLoaded) return;

    final trimmed = event.query.trim();
    final effectiveQuery = trimmed.length >= 2 ? trimmed : '';
    if (effectiveQuery == current.searchQuery &&
        effectiveQuery == _pendingQuery &&
        effectiveQuery.isEmpty) {
      return;
    }

    _pendingQuery = effectiveQuery;
    final loadResetEpoch = _loadResetEpoch;
    if (effectiveQuery.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (emit.isDone || _loadResetEpoch != loadResetEpoch) return;
    }

    final latest = state;
    if (latest is! WalletStatementsLoaded) return;
    if (_pendingQuery == latest.searchQuery) return;

    emit(latest.copyWith(isQuerying: true, effect: null));
    await _reloadSnapshot(
      emit,
      queryEpoch: ++_queryEpoch,
      searchQuery: _pendingQuery,
      searchScope: latest.searchScope,
      selectedFilter: latest.selectedFilter,
      selectedCurrency: latest.selectedCurrency,
      selectedSort: latest.selectedSort,
    );
  }

  Future<void> _onSearchScopeChanged(
    WalletStatementsSearchScopeChanged event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    if (current is! WalletStatementsLoaded) return;
    if (current.searchScope == event.scope) return;
    if (current.searchQuery.isEmpty) {
      emit(current.copyWith(searchScope: event.scope, effect: null));
      return;
    }
    emit(
      current.copyWith(
        searchScope: event.scope,
        isQuerying: true,
        effect: null,
      ),
    );
    await _reloadSnapshot(
      emit,
      queryEpoch: ++_queryEpoch,
      searchQuery: current.searchQuery,
      searchScope: event.scope,
      selectedFilter: current.selectedFilter,
      selectedCurrency: current.selectedCurrency,
      selectedSort: current.selectedSort,
    );
  }

  Future<void> _onFilterChanged(
    WalletStatementsFilterChanged event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    if (current is! WalletStatementsLoaded) return;
    if (current.selectedFilter == event.filter) return;
    emit(
      current.copyWith(
        selectedFilter: event.filter,
        isQuerying: true,
        effect: null,
      ),
    );
    await _reloadSnapshot(
      emit,
      queryEpoch: ++_queryEpoch,
      searchQuery: current.searchQuery,
      searchScope: current.searchScope,
      selectedFilter: event.filter,
      selectedCurrency: current.selectedCurrency,
      selectedSort: current.selectedSort,
    );
  }

  Future<void> _onCurrencyChanged(
    WalletStatementsCurrencyChanged event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    if (current is! WalletStatementsLoaded) return;
    await _reloadSnapshot(
      emit,
      queryEpoch: ++_queryEpoch,
      searchQuery: current.searchQuery,
      searchScope: current.searchScope,
      selectedFilter: current.selectedFilter,
      selectedCurrency: event.currency,
      selectedSort: current.selectedSort,
    );
  }

  Future<void> _onSortChanged(
    WalletStatementsSortChanged event,
    Emitter<WalletStatementsState> emit,
  ) async {
    final current = state;
    if (current is! WalletStatementsLoaded) return;
    if (current.selectedSort == event.sort) return;
    emit(
      current.copyWith(
        selectedSort: event.sort,
        isQuerying: true,
        effect: null,
      ),
    );
    await _reloadSnapshot(
      emit,
      queryEpoch: ++_queryEpoch,
      searchQuery: current.searchQuery,
      searchScope: current.searchScope,
      selectedFilter: current.selectedFilter,
      selectedCurrency: current.selectedCurrency,
      selectedSort: event.sort,
    );
  }

  Future<void> _onClear(
    WalletStatementsClearRequested event,
    Emitter<WalletStatementsState> emit,
  ) async {
    _loadResetEpoch++;
    _pendingQuery = '';
    emit(const WalletStatementsState.loading());
    final result = await _clearLedger();
    switch (result) {
      case Ok():
        await _reloadSnapshot(emit, queryEpoch: ++_queryEpoch);
      case Err(:final failure):
        emit(WalletStatementsState.error(failure.message));
    }
  }

  Future<void> _reloadSnapshot(
    Emitter<WalletStatementsState> emit, {
    required int queryEpoch,
    String searchQuery = '',
    WalletSearchScope searchScope = WalletSearchScope.all,
    WalletAccountsFilter selectedFilter = WalletAccountsFilter.all,
    String? selectedCurrency,
    WalletAccountsSort selectedSort = WalletAccountsSort.highestVolumeDesc,
    WalletStatementsEffect? effect,
  }) async {
    final result = await _listStatements(
      ListWalletStatementsParams(
        kind: selectedFilter.toAccountKind(),
        currency: selectedCurrency,
        query: searchQuery,
        searchScope: searchScope,
        sort: selectedSort,
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone || _queryEpoch != queryEpoch) return;

    switch (result) {
      case Ok(:final value):
        emit(
          WalletStatementsState.loaded(
            snapshot: value,
            searchQuery: searchQuery,
            searchScope: searchScope,
            selectedFilter: selectedFilter,
            selectedCurrency: selectedCurrency,
            selectedSort: selectedSort,
            effect: effect,
          ),
        );
      case Err(:final failure):
        emit(WalletStatementsState.error(failure.message));
    }
  }

  Future<Uint8List> exportStatement(
    AccountStatement statement,
    StatementExportFormat format,
  ) async {
    final result = await _exportStatement(
      ExportAccountStatementParams(statement: statement, format: format),
    );
    return switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => throw StateError(failure.message),
    };
  }
}
