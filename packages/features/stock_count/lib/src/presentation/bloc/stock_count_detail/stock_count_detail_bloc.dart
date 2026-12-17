import 'dart:math' as math;

import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_count_settings.dart';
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
    on<StockCountSearchScopeChanged>(
      _onSearchScopeChanged,
      transformer: restartable(),
    );
    on<StockCountFilterChanged>(
      _onFilterChanged,
      transformer: restartable(),
    );
    on<StockCountSortChanged>(
      _onSortChanged,
      transformer: restartable(),
    );
    on<StockCountFiltersReset>(
      _onFiltersReset,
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
      transformer: droppable(),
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
  static const int maxWindowItems = 180;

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
  int _queryEpoch = 0;
  int _windowStartOffset = 0;
  int _loadResetEpoch = 0;
  int _effectSeq = 0;
  String _pendingQuery = '';
  StockSearchScope _pendingSearchScope = StockSearchScope.all;
  StockCountFilter _pendingFilter = StockCountFilter.all;
  StockItemsSort _pendingSort = StockItemsSort.nameAsc;

  StockSearchScope get searchScope => _pendingSearchScope;

  int _nextEffectId() => ++_effectSeq;

  /// Searches across the entire session in local storage for barcode linking.
  Future<List<StockCountItem>> searchItemsForLinking(String query) async {
    final sessionId = _sessionId;
    if (sessionId == null) return const [];
    final res = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: query,
        limit: 50,
      ),
    );
    return switch (res) {
      Ok(value: final page) => page.items,
      Err() => const [],
    };
  }

  StockItemsFilter _toDomainFilter(StockCountFilter filter) => switch (filter) {
    StockCountFilter.all => StockItemsFilter.all,
    StockCountFilter.matched => StockItemsFilter.matched,
    StockCountFilter.surplus => StockItemsFilter.surplus,
    StockCountFilter.shortage => StockItemsFilter.shortage,
    StockCountFilter.variance => StockItemsFilter.variance,
    StockCountFilter.counted => StockItemsFilter.counted,
    StockCountFilter.uncounted => StockItemsFilter.uncounted,
    StockCountFilter.zeroExpected => StockItemsFilter.zeroExpected,
    StockCountFilter.negativeExpected => StockItemsFilter.negativeExpected,
  };

  bool _shouldFilterPositiveOnly(
    String query,
    StockCountFilter filter, {
    bool isBlindCount = false,
  }) {
    if (isBlindCount) return false;
    final settings = StockCountSettings.current;
    if (!settings.allowZeroExpectedItems &&
        !settings.allowNegativeExpectedItems) {
      return true;
    }
    return query.trim().isEmpty &&
        filter != StockCountFilter.zeroExpected &&
        filter != StockCountFilter.negativeExpected;
  }

  int _countForFilter(StockCountSession session, StockCountFilter filter) =>
      switch (filter) {
        StockCountFilter.all => session.visibleTotalItems,
        StockCountFilter.counted => session.countedItems,
        StockCountFilter.uncounted =>
          (session.visibleTotalItems - session.countedItems).clamp(
            0,
            session.visibleTotalItems,
          ),
        StockCountFilter.matched => session.matchedItems,
        StockCountFilter.surplus => session.surplusItems,
        StockCountFilter.shortage => session.shortageItems,
        StockCountFilter.variance => session.discrepancyItems,
        StockCountFilter.zeroExpected => session.zeroExpectedItems,
        StockCountFilter.negativeExpected => session.negativeExpectedItems,
      };

  bool _matchesFilter(StockCountItem item, StockCountFilter filter) =>
      switch (filter) {
        StockCountFilter.all => true,
        StockCountFilter.matched =>
          item.varianceKind == StockVarianceKind.matched,
        StockCountFilter.surplus =>
          item.varianceKind == StockVarianceKind.surplus,
        StockCountFilter.shortage =>
          item.varianceKind == StockVarianceKind.shortage,
        StockCountFilter.variance =>
          item.varianceKind == StockVarianceKind.surplus ||
              item.varianceKind == StockVarianceKind.shortage,
        StockCountFilter.counted => item.isCounted,
        StockCountFilter.uncounted =>
          item.varianceKind == StockVarianceKind.uncounted,
        StockCountFilter.zeroExpected => item.expectedTotalUnits == 0,
        StockCountFilter.negativeExpected => item.expectedTotalUnits < 0,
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
    _loadResetEpoch++;
    final queryEpoch = ++_queryEpoch;
    _windowStartOffset = 0;
    final current = state;
    if (current is StockCountDetailLoaded) {
      _pendingQuery = current.searchQuery;
      _pendingFilter = current.filter;
      _pendingSort = current.sort;
    } else {
      _pendingQuery = '';
      _pendingFilter = StockCountFilter.all;
      _pendingSort = StockItemsSort.nameAsc;
      emit(const StockCountDetailState.loading());
    }
    await _reload(
      emit,
      mutationEpoch: _mutationEpoch,
      queryEpoch: queryEpoch,
    );
  }

  Future<void> _reload(
    Emitter<StockCountDetailState> emit, {
    int? mutationEpoch,
    int? queryEpoch,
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
    final sort = prev is StockCountDetailLoaded
        ? prev.sort
        : StockItemsSort.nameAsc;
    _pendingQuery = query;
    _pendingFilter = filter;
    _pendingSort = sort;
    final activeUnit = prev is StockCountDetailLoaded
        ? prev.activeUnit
        : StockCountUnitLevel.main;
    final inlineScannerOpen =
        prev is StockCountDetailLoaded && prev.inlineScannerOpen;
    final prevSpotlight = spotlightItem ??
        (prev is StockCountDetailLoaded ? prev.spotlightItem : null);

    final effectiveQueryEpoch = queryEpoch ?? ++_queryEpoch;

    final sessionRes = await _getSession(sessionId);
    if (emit.isDone) return;
    if (mutationEpoch != null && _mutationEpoch != mutationEpoch) return;
    if (_queryEpoch != effectiveQueryEpoch) return;

    final loadedSession = switch (sessionRes) {
      Ok(value: final s) => s,
      Err() => null,
    };
    final isBlindSession =
        loadedSession?.isBlindCount ??
        (prev is StockCountDetailLoaded && prev.session.isBlindCount);

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: query,
        filter: _toDomainFilter(filter),
        positiveExpectedOnly: _shouldFilterPositiveOnly(
          query,
          filter,
          isBlindCount: isBlindSession,
        ),
        includeTotalCount: query.trim().isNotEmpty,
        sort: sort,
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone) return;
    if (mutationEpoch != null && _mutationEpoch != mutationEpoch) return;
    if (_queryEpoch != effectiveQueryEpoch) return;

    switch ((sessionRes, pageRes)) {
      case (Ok(value: final session?), Ok(value: final page)):
        final resolvedTotal = query.trim().isEmpty
            ? _countForFilter(session, filter)
            : page.totalMatching;
        emit(
          StockCountDetailState.loaded(
            session: session,
            items: page.items,
            searchQuery: query,
            filter: filter,
            sort: sort,
            activeUnit: activeUnit,
            inlineScannerOpen: inlineScannerOpen,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: resolvedTotal,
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
    var nextTotalMatching = current.totalMatching;
    final previous = oldItem ??
        (index != -1 ? current.items[index] : current.spotlightItem);
    if (index != -1) {
      if (_matchesFilter(updated, current.filter)) {
        nextItems[index] = updated;
      } else {
        nextItems.removeAt(index);
        nextTotalMatching = math.max(0, nextTotalMatching - 1);
      }
    }

    final nextSession = previous != null && previous.id == updated.id
        ? _recomputeSessionDelta(current.session, previous, updated)
        : current.session;

    return current.copyWith(
      session: nextSession,
      items: nextItems,
      totalMatching: nextTotalMatching,
      lastScannedItemId: lastScannedItemId ?? current.lastScannedItemId,
      spotlightItem: setSpotlight ? updated : current.spotlightItem,
      pendingItemIds: pendingItemIds ?? current.pendingItemIds,
      lastUndo: lastUndo ?? current.lastUndo,
      effect: effect,
    );
  }

  StockCountDetailLoaded _rollbackOptimistic(
    StockCountDetailLoaded latest, {
    required StockCountItem originalTarget,
    required StockCountItem optimisticTarget,
    required int originalIndex,
    required StockCountFilter originalFilter,
    required String originalQuery,
    required StockItemsSort originalSort,
    required StockCountDetailEffect effect,
  }) {
    final nextPending = Set<String>.of(latest.pendingItemIds)
      ..remove(originalTarget.id);
    final nextItems = List<StockCountItem>.of(latest.items);
    var nextTotalMatching = latest.totalMatching;
    final currentIndex = nextItems.indexWhere(
      (i) => i.id == originalTarget.id,
    );

    if (currentIndex != -1) {
      if (_matchesFilter(originalTarget, latest.filter)) {
        nextItems[currentIndex] = originalTarget;
      } else {
        nextItems.removeAt(currentIndex);
        nextTotalMatching = math.max(0, nextTotalMatching - 1);
      }
    } else if (originalIndex != -1 &&
        latest.filter == originalFilter &&
        latest.searchQuery == originalQuery &&
        latest.sort == originalSort &&
        _matchesFilter(originalTarget, latest.filter)) {
      final insertAt = math.min(originalIndex, nextItems.length);
      nextItems.insert(insertAt, originalTarget);
      nextTotalMatching += 1;
    }

    final nextSession = latest.pendingItemIds.contains(originalTarget.id)
        ? _recomputeSessionDelta(
            latest.session,
            optimisticTarget,
            originalTarget,
          )
        : latest.session;

    final nextSpotlight = latest.spotlightItem?.id == originalTarget.id
        ? originalTarget
        : latest.spotlightItem;

    return latest.copyWith(
      session: nextSession,
      items: nextItems,
      totalMatching: nextTotalMatching,
      spotlightItem: nextSpotlight,
      pendingItemIds: nextPending,
      effect: effect,
    );
  }

  StockCountSession _recomputeSessionDelta(
    StockCountSession session,
    StockCountItem oldItem,
    StockCountItem updated,
  ) {
    var counted = session.countedItems;
    var matched = session.matchedItems;
    var surplus = session.surplusItems;
    var shortage = session.shortageItems;
    var discrepancy = session.discrepancyItems;

    if (oldItem.isCounted) {
      counted--;
      switch (oldItem.varianceKind) {
        case StockVarianceKind.matched:
          matched--;
        case StockVarianceKind.surplus:
          surplus--;
          discrepancy--;
        case StockVarianceKind.shortage:
          shortage--;
          discrepancy--;
        case StockVarianceKind.uncounted:
          break;
      }
    }
    if (updated.isCounted) {
      counted++;
      switch (updated.varianceKind) {
        case StockVarianceKind.matched:
          matched++;
        case StockVarianceKind.surplus:
          surplus++;
          discrepancy++;
        case StockVarianceKind.shortage:
          shortage++;
          discrepancy++;
        case StockVarianceKind.uncounted:
          break;
      }
    }

    return session.copyWith(
      status: session.status == StockCountStatus.draft
          ? StockCountStatus.inProgress
          : session.status,
      countedItems: counted.clamp(0, session.totalItems),
      matchedItems: matched.clamp(0, session.totalItems),
      surplusItems: surplus.clamp(0, session.totalItems),
      shortageItems: shortage.clamp(0, session.totalItems),
      discrepancyItems: discrepancy.clamp(0, session.totalItems),
    );
  }

  Future<void> _executePendingQuery(
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    final query = _pendingQuery;
    final searchScope = _pendingSearchScope;
    final filter = _pendingFilter;
    final sort = _pendingSort;
    final queryEpoch = ++_queryEpoch;
    _windowStartOffset = 0;

    final preRead = state;
    if (preRead is StockCountDetailLoaded && !preRead.isQuerying) {
      emit(preRead.copyWith(isQuerying: true, effect: null));
    }

    final currentState = state;
    final isBlindSession =
        currentState is StockCountDetailLoaded &&
        currentState.session.isBlindCount;
    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: query,
        searchScope: searchScope,
        filter: _toDomainFilter(filter),
        positiveExpectedOnly: _shouldFilterPositiveOnly(
          query,
          filter,
          isBlindCount: isBlindSession,
        ),
        includeTotalCount: query.trim().isNotEmpty,
        sort: sort,
        offset: 0,
        limit: pageSize,
      ),
    );
    if (emit.isDone || _queryEpoch != queryEpoch) return;

    final postRead = state;
    if (postRead is! StockCountDetailLoaded) return;

    switch (pageRes) {
      case Ok(value: final page):
        final resolvedTotal = query.trim().isEmpty
            ? _countForFilter(postRead.session, filter)
            : page.totalMatching;
        emit(
          postRead.copyWith(
            searchQuery: query,
            filter: filter,
            sort: sort,
            items: page.items,
            hasMore: page.hasMore,
            isLoadingMore: false,
            isQuerying: false,
            totalMatching: resolvedTotal,
            effect: null,
          ),
        );
      case Err(:final failure):
        emit(
          postRead.copyWith(
            isQuerying: false,
            effect: StockCountDetailErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }

  Future<void> _onSearchChanged(
    StockCountSearchChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;
    final normalized = normalizeSearchDigits(event.query.trim());
    final effectiveQuery = normalized.length >= 2 ? normalized : '';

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
    if (latest is! StockCountDetailLoaded) return;
    if (_pendingQuery == latest.searchQuery &&
        _pendingFilter == latest.filter &&
        _pendingSort == latest.sort) {
      return;
    }
    await _executePendingQuery(emit);
  }

  Future<void> _onSearchScopeChanged(
    StockCountSearchScopeChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;
    if (event.scope == _pendingSearchScope) return;
    _pendingSearchScope = event.scope;
    if (_pendingQuery.isNotEmpty) {
      await _executePendingQuery(emit);
    }
  }

  Future<void> _onFilterChanged(
    StockCountFilterChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;
    if (current.session.isBlindCount &&
        event.filter != StockCountFilter.all &&
        event.filter != StockCountFilter.counted &&
        event.filter != StockCountFilter.uncounted) {
      return;
    }
    if (event.filter == _pendingFilter && current.filter == event.filter) {
      return;
    }
    _pendingFilter = event.filter;
    emit(current.copyWith(filter: event.filter, effect: null));
    await _executePendingQuery(emit);
  }

  Future<void> _onSortChanged(
    StockCountSortChanged event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;
    if (current.session.isBlindCount &&
        event.sort == StockItemsSort.varianceDesc) {
      return;
    }
    if (event.sort == _pendingSort && current.sort == event.sort) return;
    _pendingSort = event.sort;
    emit(current.copyWith(sort: event.sort, effect: null));
    await _executePendingQuery(emit);
  }

  Future<void> _onFiltersReset(
    StockCountFiltersReset event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;
    _loadResetEpoch++;
    if (current.searchQuery.isEmpty &&
        current.filter == StockCountFilter.all &&
        current.sort == StockItemsSort.nameAsc &&
        _pendingQuery.isEmpty &&
        _pendingFilter == StockCountFilter.all &&
        _pendingSort == StockItemsSort.nameAsc) {
      return;
    }
    _pendingQuery = '';
    _pendingFilter = StockCountFilter.all;
    _pendingSort = StockItemsSort.nameAsc;
    await _executePendingQuery(emit);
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

    final queryEpoch = _queryEpoch;
    emit(current.copyWith(isLoadingMore: true, effect: null));

    final pageRes = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        query: current.searchQuery,
        searchScope: _pendingSearchScope,
        filter: _toDomainFilter(current.filter),
        positiveExpectedOnly: _shouldFilterPositiveOnly(
          current.searchQuery,
          current.filter,
          isBlindCount: current.session.isBlindCount,
        ),
        includeTotalCount: false,
        sort: current.sort,
        offset: _windowStartOffset + current.items.length,
        limit: pageSize,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;
    if (_queryEpoch != queryEpoch) {
      emit(latest.copyWith(isLoadingMore: false, effect: null));
      return;
    }

    switch (pageRes) {
      case Ok(value: final page):
        final seenIds = {for (final item in latest.items) item.id};
        final nextItems = [
          ...latest.items,
          for (final item in page.items)
            if (seenIds.add(item.id)) item,
        ];
        emit(
          latest.copyWith(
            items: nextItems,
            hasMore: page.hasMore,
            isLoadingMore: false,
            totalMatching: latest.totalMatching > page.totalMatching
                ? latest.totalMatching
                : page.totalMatching,
            effect: null,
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
      emit(current.copyWith(activeUnit: event.unit, effect: null));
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
          effect: null,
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
    if (current is StockCountDetailLoaded && current.session.isCompleted) {
      return;
    }
    _mutationEpoch++;

    final activeUnit =
        event.unit ??
        (current is StockCountDetailLoaded
            ? current.activeUnit
            : StockCountUnitLevel.main);

    final openDetailsOnMatch =
        event.onComplete == null &&
        StockCountSettings.current.matchedBarcodeBehavior ==
            StockMatchedBarcodeBehavior.openDetails;
    final effectiveDelta = openDetailsOnMatch ? 0.0 : event.delta;

    if (current is StockCountDetailLoaded && event.onComplete == null) {
      emit(current.copyWith(isProcessingAction: true, effect: null));
    }

    final res = await _recordItemCount(
      RecordBarcodeCountParams(
        sessionId: sessionId,
        barcode: event.barcode,
        delta: effectiveDelta,
        unit: activeUnit,
      ),
    );
    if (emit.isDone) return;

    final latest = state;
    switch (res) {
      case Ok(value: final item?):
        if (event.onComplete != null && !event.onComplete!.isCompleted) {
          event.onComplete!.complete(item);
        }
        final detailsEffect = openDetailsOnMatch
            ? StockCountOpenItemDetailsEffect(_nextEffectId(), item)
            : null;
        if (latest is StockCountDetailLoaded) {
          final isOnPage = latest.items.any((i) => i.id == item.id);
          if (isOnPage) {
            emit(
              _applyItemUpdate(
                latest.copyWith(isProcessingAction: false),
                item,
                lastScannedItemId: item.id,
                effect: detailsEffect,
              ),
            );
          } else {
            // Off-page scan: update spotlight & refresh session KPIs without resetting pagination.
            final sessionRes = await _getSession(sessionId);
            if (emit.isDone) return;
            final postSession = state;
            if (postSession is! StockCountDetailLoaded) return;
            final refreshedSession = switch (sessionRes) {
              Ok(value: final s?) => s,
              _ => postSession.session,
            };
            emit(
              postSession.copyWith(
                session: refreshedSession,
                lastScannedItemId: item.id,
                spotlightItem: item,
                isProcessingAction: false,
                effect: detailsEffect,
              ),
            );
          }
        } else {
          await _reload(
            emit,
            lastScannedItemId: item.id,
            spotlightItem: item,
            effect: detailsEffect,
          );
        }
      case Ok(value: null):
        if (event.onComplete != null && !event.onComplete!.isCompleted) {
          event.onComplete!.complete(null);
        }
        if (!event.suppressUnknownEffect) {
          if (latest is StockCountDetailLoaded) {
            emit(
              latest.copyWith(
                isProcessingAction: false,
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
        } else if (latest is StockCountDetailLoaded &&
            latest.isProcessingAction) {
          emit(latest.copyWith(isProcessingAction: false, effect: null));
        }
      case Err(:final failure):
        if (event.onComplete != null && !event.onComplete!.isCompleted) {
          event.onComplete!.complete(null);
        }
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              isProcessingAction: false,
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

    StockCountItem? target;
    StockCountItem? optimisticTarget;
    var originalIndex = -1;
    var originalFilter = StockCountFilter.all;
    var originalQuery = '';
    var originalSort = StockItemsSort.nameAsc;
    if (current is StockCountDetailLoaded) {
      target = _findTargetItem(current, event.itemId);
      if (target != null) {
        originalIndex = current.items.indexWhere((i) => i.id == target!.id);
        originalFilter = current.filter;
        originalQuery = current.searchQuery;
        originalSort = current.sort;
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
        optimisticTarget = optimistic;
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
        if (latest is StockCountDetailLoaded) {
          if (target != null && optimisticTarget != null) {
            emit(
              _rollbackOptimistic(
                latest,
                originalTarget: target,
                optimisticTarget: optimisticTarget,
                originalIndex: originalIndex,
                originalFilter: originalFilter,
                originalQuery: originalQuery,
                originalSort: originalSort,
                effect: StockCountDetailErrorEffect(
                  _nextEffectId(),
                  failure.message,
                ),
              ),
            );
          } else {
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
  }

  Future<void> _onMatchExpected(
    StockCountItemMatchedExpected event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    if (current is! StockCountDetailLoaded ||
        current.session.isCompleted ||
        current.session.isBlindCount) {
      return;
    }
    final target = _findTargetItem(current, event.itemId);
    if (target == null) return;
    if (target.expectedBreakdown.main < 0 ||
        target.expectedBreakdown.sub < 0 ||
        target.expectedBreakdown.analytical < 0) {
      return;
    }
    _mutationEpoch++;

    final originalIndex = current.items.indexWhere((i) => i.id == target.id);
    final originalFilter = current.filter;
    final originalQuery = current.searchQuery;
    final originalSort = current.sort;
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
        if (latest is StockCountDetailLoaded) {
          emit(
            _rollbackOptimistic(
              latest,
              originalTarget: target,
              optimisticTarget: optimistic,
              originalIndex: originalIndex,
              originalFilter: originalFilter,
              originalQuery: originalQuery,
              originalSort: originalSort,
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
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
    if (target == null || !target.isCounted) return;
    _mutationEpoch++;

    final originalIndex = current.items.indexWhere((i) => i.id == target.id);
    final originalFilter = current.filter;
    final originalQuery = current.searchQuery;
    final originalSort = current.sort;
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
        if (latest is StockCountDetailLoaded) {
          emit(
            _rollbackOptimistic(
              latest,
              originalTarget: target,
              optimisticTarget: optimistic,
              originalIndex: originalIndex,
              originalFilter: originalFilter,
              originalQuery: originalQuery,
              originalSort: originalSort,
              effect: StockCountDetailErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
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
      emit(current.copyWith(isFinalizing: true, effect: null));
    }
    _mutationEpoch++;

    final res = await _finalizeSession(sessionId);
    if (emit.isDone) return;

    switch (res) {
      case Ok(value: final finalizedSession):
        final latest = state;
        if (latest is StockCountDetailLoaded) {
          emit(
            latest.copyWith(
              session: finalizedSession,
              isFinalizing: false,
              effect: StockCountFinalizedEffect(_nextEffectId()),
            ),
          );
        } else {
          await _reload(
            emit,
            effect: StockCountFinalizedEffect(_nextEffectId()),
          );
        }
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

  Future<StockCountItem?> findNextUncountedItem() async {
    final current = state;
    if (current is StockCountDetailLoaded) {
      final inWindow = current.items.where((i) => !i.isCounted).firstOrNull;
      if (inWindow != null) return inWindow;
    }
    final sessionId = _sessionId;
    if (sessionId == null) return null;
    final res = await _listItemsPage(
      ListSessionItemsPageParams(
        sessionId: sessionId,
        filter: StockItemsFilter.uncounted,
        sort: StockItemsSort.nameAsc,
        offset: 0,
        limit: 1,
      ),
    );
    return switch (res) {
      Ok(value: final page) => page.items.firstOrNull,
      Err() => null,
    };
  }

  Future<void> _onExportRequested(
    StockCountExportRequested event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final current = state;
    final sessionId = _sessionId;
    if (current is! StockCountDetailLoaded || sessionId == null) return;

    final requestedFilter = event.filter ?? current.filter;
    final effectiveFilter =
        current.session.isBlindCount &&
            requestedFilter != StockCountFilter.all &&
            requestedFilter != StockCountFilter.counted &&
            requestedFilter != StockCountFilter.uncounted
        ? StockCountFilter.all
        : requestedFilter;
    final res = await _listAllItems(sessionId);
    if (emit.isDone) return;

    final latest = state;
    if (latest is! StockCountDetailLoaded) return;

    switch (res) {
      case Ok(value: final items):
        final filteredItems = effectiveFilter == StockCountFilter.all
            ? items
            : items
                  .where((item) => _matchesFilter(item, effectiveFilter))
                  .toList(growable: false);
        emit(
          latest.copyWith(
            effect: StockCountExportReadyEffect(
              _nextEffectId(),
              latest.session,
              filteredItems,
              filter: effectiveFilter,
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
          StockCountFilter.surplus =>
            item.varianceKind == StockVarianceKind.surplus,
          StockCountFilter.shortage =>
            item.varianceKind == StockVarianceKind.shortage,
          StockCountFilter.variance =>
            item.varianceKind == StockVarianceKind.surplus ||
                item.varianceKind == StockVarianceKind.shortage,
          StockCountFilter.counted => item.isCounted,
          StockCountFilter.uncounted =>
            item.varianceKind == StockVarianceKind.uncounted,
          StockCountFilter.zeroExpected => item.expectedTotalUnits == 0,
          StockCountFilter.negativeExpected => item.expectedTotalUnits < 0,
        };
        if (!matchesFilter) return false;
        if (q.isEmpty) return true;
        return item.name.toLowerCase().contains(q) ||
            item.sku.toLowerCase().contains(q) ||
            item.barcode.toLowerCase().contains(q);
      })
      .toList(growable: false);
}
