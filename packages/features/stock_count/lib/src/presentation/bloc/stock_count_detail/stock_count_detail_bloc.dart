import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_quantity_breakdown.dart';
import '../../../domain/repositories/stock_count_repository.dart';
import '../../../domain/usecases/finalize_stock_session.dart';
import '../../../domain/usecases/get_stock_session.dart';
import '../../../domain/usecases/list_session_items.dart';
import '../../../domain/usecases/record_item_count.dart';
import 'stock_count_detail_event.dart';
import 'stock_count_detail_state.dart';

@injectable
class StockCountDetailBloc
    extends Bloc<StockCountDetailEvent, StockCountDetailState> {
  StockCountDetailBloc(
    this._getSession,
    this._listItemsPage,
    this._recordItemCount,
    this._setItemCountedQty,
    this._finalizeSession,
    this._repository,
  ) : super(const StockCountDetailState.initial()) {
    on<StockCountDetailLoadRequested>(_onLoad);
    on<StockCountSearchChanged>(
      _onSearchChanged,
      transformer: restartable(),
    );
    on<StockCountFilterChanged>(
      _onFilterChanged,
      transformer: restartable(),
    );
    on<StockCountNextPageRequested>(
      _onNextPageRequested,
      transformer: droppable(),
    );
    on<StockCountActiveUnitChanged>(_onActiveUnitChanged);
    on<StockCountInlineScannerToggled>(_onInlineScannerToggled);
    on<StockCountBarcodeScanned>(_onBarcodeScanned);
    on<StockCountBatchScanned>(_onBatchScanned);
    on<StockCountItemQtyUpdated>(_onQtyUpdated);
    on<StockCountItemMatchedExpected>(_onMatchExpected);
    on<StockCountItemAdded>(_onItemAdded);
    on<StockCountSessionFinalized>(_onFinalized);
    on<StockCountUnknownBarcodeDismissed>(_onUnknownDismissed);
  }

  static const int pageSize = 30;

  final GetStockSessionUseCase _getSession;
  final ListSessionItemsPageUseCase _listItemsPage;
  final RecordItemCountUseCase _recordItemCount;
  final SetItemCountedQtyUseCase _setItemCountedQty;
  final FinalizeStockSessionUseCase _finalizeSession;
  final StockCountRepository _repository;

  String? _sessionId;

  StockItemsFilter _toDomainFilter(StockCountFilter filter) => switch (filter) {
    StockCountFilter.all => StockItemsFilter.all,
    StockCountFilter.matched => StockItemsFilter.matched,
    StockCountFilter.variance => StockItemsFilter.variance,
    StockCountFilter.uncounted => StockItemsFilter.uncounted,
  };

  Future<void> _onLoad(
    StockCountDetailLoadRequested event,
    Emitter<StockCountDetailState> emit,
  ) async {
    _sessionId = event.sessionId;
    if (state is! StockCountDetailLoaded) {
      emit(const StockCountDetailState.loading());
    }
    await _reload(emit);
  }

  Future<void> _reload(
    Emitter<StockCountDetailState> emit, {
    String? lastScannedItemId,
    String? unknownBarcode,
    String? infoMessage,
    String? errorMessage,
  }) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    final prev = state;
    final query = prev is StockCountDetailLoaded ? prev.searchQuery : '';
    final filter = prev is StockCountDetailLoaded
        ? prev.filter
        : StockCountFilter.all;
    final activeUnit = prev is StockCountDetailLoaded
        ? prev.activeUnit
        : StockCountUnitLevel.main;
    final inlineScannerOpen =
        prev is StockCountDetailLoaded && prev.inlineScannerOpen;

    final sessionRes = await _getSession(sessionId);
    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: query,
        filter: _toDomainFilter(filter),
        offset: 0,
        limit: pageSize,
      ),
    );

    switch ((sessionRes, pageRes)) {
      case (Ok(value: final session?), Ok(value: final page)):
        emit(
          StockCountDetailState.loaded(
            session: session,
            items: page.items,
            searchQuery: query,
            filter: filter,
            activeUnit: activeUnit,
            inlineScannerOpen: inlineScannerOpen,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: page.totalMatching,
            lastScannedItemId: lastScannedItemId,
            unknownBarcode: unknownBarcode,
            infoMessage: infoMessage,
            errorMessage: errorMessage,
          ),
        );
      case (Ok(value: null), _):
        emit(
          const StockCountDetailState.failure('Stock count session not found'),
        );
      case (Err(:final failure), _):
        emit(StockCountDetailState.failure(failure.message));
      case (_, Err(:final failure)):
        emit(StockCountDetailState.failure(failure.message));
    }
  }

  bool _emitOptimisticItem(
    Emitter<StockCountDetailState> emit,
    StockCountItem updated, {
    String? lastScannedItemId,
    String? infoMessage,
  }) {
    final current = state;
    if (current is! StockCountDetailLoaded) return false;

    final index = current.items.indexWhere((i) => i.id == updated.id);
    if (index == -1) return false;

    final oldItem = current.items[index];
    final nextItems = List<StockCountItem>.of(current.items);
    nextItems[index] = updated;

    emit(
      current.copyWith(
        session: _recomputeSessionDelta(current.session, oldItem, updated),
        items: nextItems,
        lastScannedItemId: lastScannedItemId ?? current.lastScannedItemId,
        infoMessage: infoMessage,
        errorMessage: null,
      ),
    );
    return true;
  }

  StockCountSession _recomputeSessionDelta(
    StockCountSession session,
    StockCountItem oldItem,
    StockCountItem updated,
  ) {
    var counted = session.countedItems;
    var matched = session.matchedItems;
    var discrepancy = session.discrepancyItems;

    if (oldItem.isCounted) {
      counted--;
      if (oldItem.varianceKind == StockVarianceKind.matched) {
        matched--;
      } else {
        discrepancy--;
      }
    }
    if (updated.isCounted) {
      counted++;
      if (updated.varianceKind == StockVarianceKind.matched) {
        matched++;
      } else {
        discrepancy++;
      }
    }

    return session.copyWith(
      status: session.status == StockCountStatus.draft
          ? StockCountStatus.inProgress
          : session.status,
      countedItems: counted.clamp(0, session.totalItems),
      matchedItems: matched.clamp(0, session.totalItems),
      discrepancyItems: discrepancy.clamp(0, session.totalItems),
    );
  }

  Future<void> _onSearchChanged(
    StockCountSearchChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;

    if (event.query.trim().isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (emit.isDone) return;
    }

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: event.query,
        filter: _toDomainFilter(latest.filter),
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone) return;

    switch (pageRes) {
      case Ok(value: final page):
        emit(
          latest.copyWith(
            searchQuery: event.query,
            items: page.items,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: page.totalMatching,
            infoMessage: null,
            errorMessage: null,
          ),
        );
      case Err(:final failure):
        emit(latest.copyWith(errorMessage: failure.message));
    }
  }

  Future<void> _onFilterChanged(
    StockCountFilterChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: current.searchQuery,
        filter: _toDomainFilter(event.filter),
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone) return;

    switch (pageRes) {
      case Ok(value: final page):
        emit(
          current.copyWith(
            filter: event.filter,
            items: page.items,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: page.totalMatching,
            infoMessage: null,
            errorMessage: null,
          ),
        );
      case Err(:final failure):
        emit(current.copyWith(errorMessage: failure.message));
    }
  }

  Future<void> _onNextPageRequested(
    StockCountNextPageRequested event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded ||
        sessionId == null ||
        !current.hasMore ||
        current.isLoadingMore) {
      return;
    }

    emit(current.copyWith(isLoadingMore: true, errorMessage: null));

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: current.searchQuery,
        filter: _toDomainFilter(current.filter),
        offset: current.items.length,
        limit: pageSize,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;

    switch (pageRes) {
      case Ok(value: final page):
        emit(
          latest.copyWith(
            items: [...latest.items, ...page.items],
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: page.totalMatching,
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            isLoadingMore: false,
            errorMessage: failure.message,
          ),
        );
    }
  }

  void _onActiveUnitChanged(
    StockCountActiveUnitChanged event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(
        current.copyWith(
          activeUnit: event.unit,
          infoMessage: null,
          errorMessage: null,
        ),
      );
    }
  }

  void _onInlineScannerToggled(
    StockCountInlineScannerToggled event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(
        current.copyWith(
          inlineScannerOpen: !current.inlineScannerOpen,
          infoMessage: null,
          errorMessage: null,
        ),
      );
    }
  }

  Future<void> _onBarcodeScanned(
    StockCountBarcodeScanned event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    final current = state;
    final activeUnit = current is StockCountDetailLoaded
        ? current.activeUnit
        : StockCountUnitLevel.main;
    final res = await _recordItemCount(
      RecordBarcodeCountParams(
        sessionId: sessionId,
        barcode: event.barcode,
        delta: event.delta,
        unit: activeUnit,
      ),
    );
    switch (res) {
      case Ok(value: final item?):
        final updated = _emitOptimisticItem(
          emit,
          item,
          lastScannedItemId: item.id,
          infoMessage: '${item.name}: ${item.countedBreakdown.formatCompact()}',
        );
        if (!updated) {
          await _reload(
            emit,
            lastScannedItemId: item.id,
            infoMessage:
                '${item.name}: ${item.countedBreakdown.formatCompact()}',
          );
        }
      case Ok(value: null):
        await _reload(emit, unknownBarcode: event.barcode);
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  Future<void> _onBatchScanned(
    StockCountBatchScanned event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null || event.items.isEmpty) return;

    final deltas = <String, double>{};
    for (final item in event.items) {
      deltas[item.rawValue] = (deltas[item.rawValue] ?? 0) + item.quantity;
    }

    final applied = await _repository.applyBatchCounts(
      sessionId: sessionId,
      barcodeDeltas: deltas,
    );
    await _reload(emit, infoMessage: 'Batch applied ($applied)');
  }

  Future<void> _onQtyUpdated(
    StockCountItemQtyUpdated event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: event.itemId,
        mainQty: event.mainQty,
        subQty: event.subQty,
        analyticalQty: event.analyticalQty,
        notes: event.notes,
      ),
    );
    switch (res) {
      case Ok(value: final item):
        if (!_emitOptimisticItem(emit, item)) {
          await _reload(emit);
        }
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  Future<void> _onMatchExpected(
    StockCountItemMatchedExpected event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is! StockCountDetailLoaded) return;
    final target = current.items.where((i) => i.id == event.itemId).firstOrNull;
    if (target == null) return;

    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: target.id,
        mainQty: target.expectedBreakdown.main,
        subQty: target.expectedBreakdown.sub,
        analyticalQty: target.expectedBreakdown.analytical,
      ),
    );
    switch (res) {
      case Ok(value: final item):
        _emitOptimisticItem(emit, item, lastScannedItemId: item.id);
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  Future<void> _onItemAdded(
    StockCountItemAdded event,
    Emitter<StockCountDetailState> emit,
  ) async {
    await _repository.upsertItem(event.input);
    await _reload(emit);
  }

  Future<void> _onFinalized(
    StockCountSessionFinalized event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    final res = await _finalizeSession(sessionId);
    switch (res) {
      case Ok():
        await _reload(emit);
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  void _onUnknownDismissed(
    StockCountUnknownBarcodeDismissed event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(current.copyWith(unknownBarcode: null));
    }
  }
}

/// Filters [items] by [filter] and [query].
List<StockCountItem> filterStockCountItems(
  List<StockCountItem> items, {
  required StockCountFilter filter,
  required String query,
}) {
  final q = query.trim().toLowerCase();
  return items
      .where((item) {
        final matchesFilter = switch (filter) {
          StockCountFilter.all => true,
          StockCountFilter.matched =>
            item.varianceKind == StockVarianceKind.matched,
          StockCountFilter.variance =>
            item.varianceKind == StockVarianceKind.surplus ||
                item.varianceKind == StockVarianceKind.shortage,
          StockCountFilter.uncounted =>
            item.varianceKind == StockVarianceKind.uncounted,
        };
        if (!matchesFilter) return false;
        if (q.isEmpty) return true;
        return item.name.toLowerCase().contains(q) ||
            item.sku.toLowerCase().contains(q) ||
            item.barcode.toLowerCase().contains(q);
      })
      .toList(growable: false);
}
