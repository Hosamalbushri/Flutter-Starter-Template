import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_quantity_breakdown.dart';
import '../../../domain/usecases/apply_batch_counts.dart';
import '../../../domain/usecases/finalize_stock_session.dart';
import '../../../domain/usecases/get_stock_session.dart';
import '../../../domain/usecases/link_barcode_to_item.dart';
import '../../../domain/usecases/list_session_items.dart';
import '../../../domain/usecases/record_item_count.dart';
import '../../../domain/usecases/upsert_stock_item.dart';
import 'stock_count_detail_event.dart';
import 'stock_count_detail_state.dart';

@injectable
class StockCountDetailBloc
    extends Bloc<StockCountDetailEvent, StockCountDetailState> {
  StockCountDetailBloc(
    this._getSession,
    this._listItemsPage,
    this._listAllItems,
    this._recordItemCount,
    this._setItemCountedQty,
    this._applyBatchCounts,
    this._upsertStockItem,
    this._linkBarcodeToItem,
    this._finalizeSession,
  ) : super(const StockCountDetailState.initial()) {
    on<StockCountDetailLoadRequested>(_onLoad, transformer: restartable());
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
    on<StockCountBarcodeScanned>(
      _onBarcodeScanned,
      transformer: sequential(),
    );
    on<StockCountBatchScanned>(
      _onBatchScanned,
      transformer: sequential(),
    );
    on<StockCountItemQtyUpdated>(
      _onQtyUpdated,
      transformer: sequential(),
    );
    on<StockCountItemMatchedExpected>(
      _onMatchExpected,
      transformer: sequential(),
    );
    on<StockCountItemResetToUncounted>(
      _onResetToUncounted,
      transformer: sequential(),
    );
    on<StockCountLastActionUndone>(
      _onLastActionUndone,
      transformer: sequential(),
    );
    on<StockCountBarcodeLinkedToItem>(
      _onBarcodeLinkedToItem,
      transformer: sequential(),
    );
    on<StockCountItemAdded>(
      _onItemAdded,
      transformer: sequential(),
    );
    on<StockCountSessionFinalized>(
      _onFinalized,
      transformer: sequential(),
    );
    on<StockCountUnknownBarcodeDismissed>(_onUnknownDismissed);
    on<StockCountExportRequested>(_onExportRequested, transformer: droppable());
  }

  static const int pageSize = 30;

  final GetStockSessionUseCase _getSession;
  final ListSessionItemsPageUseCase _listItemsPage;
  final ListSessionItemsUseCase _listAllItems;
  final RecordItemCountUseCase _recordItemCount;
  final SetItemCountedQtyUseCase _setItemCountedQty;
  final ApplyBatchCountsUseCase _applyBatchCounts;
  final UpsertStockItemUseCase _upsertStockItem;
  final LinkBarcodeToItemUseCase _linkBarcodeToItem;
  final FinalizeStockSessionUseCase _finalizeSession;

  String? _sessionId;
  int _mutationEpoch = 0;
  int _effectSeq = 0;

  int _nextEffectId() => ++_effectSeq;

  StockItemsFilter _toDomainFilter(StockCountFilter filter) => switch (filter) {
    StockCountFilter.all => StockItemsFilter.all,
    StockCountFilter.matched => StockItemsFilter.matched,
    StockCountFilter.variance => StockItemsFilter.variance,
    StockCountFilter.uncounted => StockItemsFilter.uncounted,
  };

  StockCountItem? _findTargetItem(StockCountDetailLoaded current, String id) {
    for (final item in current.items) {
      if (item.id == id) return item;
    }
    if (current.spotlightItem?.id == id) {
      return current.spotlightItem;
    }
    return null;
  }

  Future<void> _onLoad(
    StockCountDetailLoadRequested event,
    Emitter<StockCountDetailState> emit,
  ) async {
    _sessionId = event.sessionId;
    if (state is! StockCountDetailLoaded) {
      emit(const StockCountDetailState.loading());
    }
    await _reload(emit, epoch: _mutationEpoch);
  }

  Future<void> _reload(
    Emitter<StockCountDetailState> emit, {
    int? epoch,
    String? lastScannedItemId,
    StockCountItem? spotlightItem,
    StockCountUndoSnapshot? lastUndo,
    StockCountDetailEffect? effect,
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
    final prevSpotlight = spotlightItem ??
        (prev is StockCountDetailLoaded ? prev.spotlightItem : null);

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
    if (emit.isDone) return;
    if (epoch != null && _mutationEpoch != epoch) return;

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
            spotlightItem: prevSpotlight,
            lastUndo: lastUndo,
            effect: effect,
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

  StockCountDetailLoaded _applyItemUpdate(
    StockCountDetailLoaded current,
    StockCountItem updated, {
    StockCountItem? oldItem,
    String? lastScannedItemId,
    bool setSpotlight = true,
    Set<String>? pendingItemIds,
    StockCountUndoSnapshot? lastUndo,
    StockCountDetailEffect? effect,
  }) {
    final index = current.items.indexWhere((i) => i.id == updated.id);
    final nextItems = List<StockCountItem>.of(current.items);
    final previous = oldItem ??
        (index != -1 ? current.items[index] : current.spotlightItem);
    if (index != -1) {
      nextItems[index] = updated;
    }

    final nextSession = previous != null && previous.id == updated.id
        ? _recomputeSessionDelta(current.session, previous, updated)
        : current.session;

    return current.copyWith(
      session: nextSession,
      items: nextItems,
      lastScannedItemId: lastScannedItemId ?? current.lastScannedItemId,
      spotlightItem: setSpotlight ? updated : current.spotlightItem,
      pendingItemIds: pendingItemIds ?? current.pendingItemIds,
      lastUndo: lastUndo ?? current.lastUndo,
      effect: effect ?? current.effect,
    );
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
    final epoch = _mutationEpoch;

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: event.query,
        filter: _toDomainFilter(latest.filter),
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone || _mutationEpoch != epoch) return;

    final postRead = state;
    if (postRead is! StockCountDetailLoaded) return;

    switch (pageRes) {
      case Ok(value: final page):
        emit(
          postRead.copyWith(
            searchQuery: event.query,
            items: page.items,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: page.totalMatching,
          ),
        );
      case Err(:final failure):
        emit(
          postRead.copyWith(
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }

  Future<void> _onFilterChanged(
    StockCountFilterChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;
    final epoch = _mutationEpoch;

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: current.searchQuery,
        filter: _toDomainFilter(event.filter),
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone || _mutationEpoch != epoch) return;

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;

    switch (pageRes) {
      case Ok(value: final page):
        emit(
          latest.copyWith(
            filter: event.filter,
            items: page.items,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: page.totalMatching,
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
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

    final epoch = _mutationEpoch;
    emit(current.copyWith(isLoadingMore: true));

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
    if (_mutationEpoch != epoch) {
      emit(latest.copyWith(isLoadingMore: false));
      return;
    }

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
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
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
      emit(current.copyWith(activeUnit: event.unit));
    }
  }

  void _onInlineScannerToggled(
    StockCountInlineScannerToggled event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(current.copyWith(inlineScannerOpen: !current.inlineScannerOpen));
    }
  }

  Future<void> _onBarcodeScanned(
    StockCountBarcodeScanned event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    final current = state;
    if (current is StockCountDetailLoaded && current.session.isCompleted) {
      return;
    }
    _mutationEpoch++;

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
    if (emit.isDone) return;

    final latest = state;
    switch (res) {
      case Ok(value: final item?):
        if (latest is StockCountDetailLoaded) {
          final isOnPage = latest.items.any((i) => i.id == item.id);
          if (isOnPage) {
            emit(
              _applyItemUpdate(
                latest,
                item,
                lastScannedItemId: item.id,
              ),
            );
          } else {
            // Off-page scan: update spotlight & refresh session KPIs without resetting pagination.
            final sessionRes = await _getSession(sessionId);
            final refreshedSession = switch (sessionRes) {
              Ok(value: final s?) => s,
              _ => latest.session,
            };
            emit(
              latest.copyWith(
                session: refreshedSession,
                lastScannedItemId: item.id,
                spotlightItem: item,
              ),
            );
          }
        } else {
          await _reload(
            emit,
            lastScannedItemId: item.id,
            spotlightItem: item,
          );
        }
      case Ok(value: null):
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              effect: StockCountUnknownBarcodeEffect(
                _nextEffectId(),
                event.barcode,
              ),
            ),
          );
        } else {
          await _reload(
            emit,
            effect: StockCountUnknownBarcodeEffect(
              _nextEffectId(),
              event.barcode,
            ),
          );
        }
      case Err(:final failure):
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else {
          await _reload(
            emit,
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          );
        }
    }
  }

  Future<void> _onBatchScanned(
    StockCountBatchScanned event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null || event.items.isEmpty) return;
    final current = state;
    if (current is StockCountDetailLoaded && current.session.isCompleted) {
      return;
    }
    _mutationEpoch++;

    final activeUnit = current is StockCountDetailLoaded
        ? current.activeUnit
        : StockCountUnitLevel.main;

    final deltas = <String, double>{};
    for (final item in event.items) {
      deltas[item.rawValue] = (deltas[item.rawValue] ?? 0) + item.quantity;
    }

    final res = await _applyBatchCounts(
      ApplyBatchCountsParams(
        sessionId: sessionId,
        barcodeDeltas: deltas,
        unit: activeUnit,
      ),
    );
    if (emit.isDone) return;

    switch (res) {
      case Ok(value: final applied):
        await _reload(
          emit,
          effect: StockCountBatchAppliedEffect(_nextEffectId(), applied),
        );
      case Err(:final failure):
        final latest = state;
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
    }
  }

  Future<void> _onQtyUpdated(
    StockCountItemQtyUpdated event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is StockCountDetailLoaded && current.session.isCompleted) {
      return;
    }
    _mutationEpoch++;

    StockCountDetailLoaded? preOptimistic;
    StockCountItem? target;
    if (current is StockCountDetailLoaded) {
      target = _findTargetItem(current, event.itemId);
      if (target != null) {
        preOptimistic = current;
        final normalized = StockQuantityBreakdown(
          main: event.mainQty,
          sub: event.subQty,
          analytical: event.analyticalQty,
        ).normalize(
          subFactor: target.subUnitFactor,
          analyticalFactor: target.analyticalUnitFactor,
        );
        final optimistic = target.copyWith(
          countedBreakdown: normalized,
          countedQty: normalized.toMainEquivalent(
            subFactor: target.subUnitFactor,
            analyticalFactor: target.analyticalUnitFactor,
          ),
          isCounted: true,
          notes: event.notes ?? target.notes,
        );
        emit(
          _applyItemUpdate(
            current,
            optimistic,
            oldItem: target,
            lastScannedItemId: target.id,
            pendingItemIds: {...current.pendingItemIds, target.id},
          ),
        );
      }
    }

    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: event.itemId,
        mainQty: event.mainQty,
        subQty: event.subQty,
        analyticalQty: event.analyticalQty,
        notes: event.notes,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    switch (res) {
      case Ok(value: final item):
        if (latest is StockCountDetailLoaded) {
          final nextPending = Set<String>.of(latest.pendingItemIds)
            ..remove(item.id);
          emit(
            _applyItemUpdate(
              latest,
              item,
              oldItem: target != null ? _findTargetItem(latest, item.id) : null,
              lastScannedItemId: item.id,
              pendingItemIds: nextPending,
            ),
          );
        } else {
          await _reload(emit, spotlightItem: item, lastScannedItemId: item.id);
        }
      case Err(:final failure):
        if (preOptimistic != null) {
          emit(
            preOptimistic.copyWith(
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
    }
  }

  Future<void> _onMatchExpected(
    StockCountItemMatchedExpected event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is! StockCountDetailLoaded || current.session.isCompleted) {
      return;
    }
    final target = _findTargetItem(current, event.itemId);
    if (target == null) return;
    _mutationEpoch++;

    final preOptimistic = current;
    final optimistic = target.copyWith(
      countedBreakdown: target.expectedBreakdown,
      countedQty: target.expectedQty,
      isCounted: true,
    );
    emit(
      _applyItemUpdate(
        current,
        optimistic,
        oldItem: target,
        lastScannedItemId: target.id,
        pendingItemIds: {...current.pendingItemIds, target.id},
      ),
    );

    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: target.id,
        mainQty: target.expectedBreakdown.main,
        subQty: target.expectedBreakdown.sub,
        analyticalQty: target.expectedBreakdown.analytical,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    switch (res) {
      case Ok(value: final item):
        if (latest is StockCountDetailLoaded) {
          final nextPending = Set<String>.of(latest.pendingItemIds)
            ..remove(item.id);
          emit(
            _applyItemUpdate(
              latest,
              item,
              oldItem: _findTargetItem(latest, item.id),
              lastScannedItemId: item.id,
              pendingItemIds: nextPending,
              lastUndo: StockCountUndoSnapshot(
                previousItem: target,
                itemName: item.name,
              ),
              effect: StockCountUndoAvailableEffect(_nextEffectId(), item.name),
            ),
          );
        }
      case Err(:final failure):
        emit(
          preOptimistic.copyWith(
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }

  Future<void> _onResetToUncounted(
    StockCountItemResetToUncounted event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is! StockCountDetailLoaded || current.session.isCompleted) {
      return;
    }
    final target = _findTargetItem(current, event.itemId);
    if (target == null) return;
    _mutationEpoch++;

    final preOptimistic = current;
    final optimistic = target.copyWith(
      countedBreakdown: const StockQuantityBreakdown(),
      countedQty: 0,
      isCounted: false,
    );
    emit(
      _applyItemUpdate(
        current,
        optimistic,
        oldItem: target,
        pendingItemIds: {...current.pendingItemIds, target.id},
      ),
    );

    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: target.id,
        mainQty: 0,
        markUncounted: true,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    switch (res) {
      case Ok(value: final item):
        if (latest is StockCountDetailLoaded) {
          final nextPending = Set<String>.of(latest.pendingItemIds)
            ..remove(item.id);
          emit(
            _applyItemUpdate(
              latest,
              item,
              oldItem: _findTargetItem(latest, item.id),
              pendingItemIds: nextPending,
              lastUndo: StockCountUndoSnapshot(
                previousItem: target,
                itemName: item.name,
              ),
              effect: StockCountUndoAvailableEffect(_nextEffectId(), item.name),
            ),
          );
        }
      case Err(:final failure):
        emit(
          preOptimistic.copyWith(
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }

  Future<void> _onLastActionUndone(
    StockCountLastActionUndone event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is! StockCountDetailLoaded ||
        current.session.isCompleted ||
        current.lastUndo == null) {
      return;
    }
    _mutationEpoch++;

    final prev = current.lastUndo!.previousItem;
    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: prev.id,
        mainQty: prev.countedBreakdown.main,
        subQty: prev.countedBreakdown.sub,
        analyticalQty: prev.countedBreakdown.analytical,
        notes: prev.notes,
        markUncounted: !prev.isCounted,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;

    switch (res) {
      case Ok(value: final restored):
        emit(
          _applyItemUpdate(
            latest.copyWith(lastUndo: null),
            restored,
            lastScannedItemId: restored.id,
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }

  Future<void> _onBarcodeLinkedToItem(
    StockCountBarcodeLinkedToItem event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is StockCountDetailLoaded && current.session.isCompleted) {
      return;
    }
    _mutationEpoch++;

    final res = await _linkBarcodeToItem(
      LinkBarcodeToItemParams(
        itemId: event.itemId,
        barcode: event.barcode,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    switch (res) {
      case Ok(value: final item):
        if (latest is StockCountDetailLoaded) {
          emit(
            _applyItemUpdate(
              latest,
              item,
              lastScannedItemId: item.id,
              effect: StockCountBarcodeLinkedEffect(_nextEffectId(), item.name),
            ),
          );
        } else {
          await _reload(
            emit,
            lastScannedItemId: item.id,
            spotlightItem: item,
            effect: StockCountBarcodeLinkedEffect(_nextEffectId(), item.name),
          );
        }
      case Err(:final failure):
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
    }
  }

  Future<void> _onItemAdded(
    StockCountItemAdded event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is StockCountDetailLoaded && current.session.isCompleted) {
      return;
    }
    _mutationEpoch++;

    final res = await _upsertStockItem(event.input);
    if (emit.isDone) return;

    switch (res) {
      case Ok(value: final item):
        await _reload(
          emit,
          lastScannedItemId: item.id,
          spotlightItem: item,
        );
      case Err(:final failure):
        final latest = state;
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
    }
  }

  Future<void> _onFinalized(
    StockCountSessionFinalized event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    final current = state;
    if (current is StockCountDetailLoaded) {
      if (current.session.isCompleted || current.isFinalizing) return;
      emit(current.copyWith(isFinalizing: true));
    }
    _mutationEpoch++;

    final res = await _finalizeSession(sessionId);
    if (emit.isDone) return;

    switch (res) {
      case Ok():
        await _reload(
          emit,
          effect: StockCountFinalizedEffect(_nextEffectId()),
        );
      case Err(:final failure):
        final latest = state;
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              isFinalizing: false,
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else {
          await _reload(
            emit,
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          );
        }
    }
  }

  void _onUnknownDismissed(
    StockCountUnknownBarcodeDismissed event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(current.copyWith(effect: null));
    }
  }

  Future<void> _onExportRequested(
    StockCountExportRequested event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;

    final res = await _listAllItems(sessionId);
    if (emit.isDone) return;

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;

    switch (res) {
      case Ok(value: final items):
        emit(
          latest.copyWith(
            effect: StockCountExportReadyEffect(
              _nextEffectId(),
              latest.session,
              items,
            ),
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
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
