import 'dart:async';
import 'dart:math' as math;

import 'package:architecture/architecture.dart';
import 'package:database/database.dart';
import 'package:document_engine/document_engine.dart';
import 'package:feature_stock_count/feature_stock_count.dart';
import 'package:feature_stock_count/src/domain/services/stock_count_import_definition.dart';
import 'package:feature_stock_count/src/domain/services/stock_count_import_row_mapper.dart';
import 'package:feature_stock_count/src/domain/services/stock_count_streaming_persistence_adapter.dart';
import 'package:feature_stock_count/src/data/local/stock_count_entity_mapper.dart';
import 'package:feature_stock_count/src/data/local/stock_count_local_data_source.dart';
import 'package:feature_stock_count/src/data/repositories/stock_count_repository_impl.dart';
import 'package:feature_stock_count/src/data/sync/stock_count_delta_queue.dart';
import 'package:feature_stock_count/src/domain/entities/stock_merge_compare.dart';
import 'package:feature_stock_count/src/domain/repositories/stock_count_repository.dart';
import 'package:feature_stock_count/src/domain/usecases/apply_batch_counts.dart';
import 'package:feature_stock_count/src/domain/usecases/compare_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/create_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/delete_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/finalize_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/get_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/link_barcode_to_item.dart';
import 'package:feature_stock_count/src/domain/usecases/list_session_items.dart';
import 'package:feature_stock_count/src/domain/usecases/list_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/merge_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/record_item_count.dart';
import 'package:feature_stock_count/src/domain/usecases/upsert_stock_item.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_comparison/stock_comparison_cubit.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_event.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_state.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_event.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rev_sync/rev_sync.dart';

class _MockRepo extends Mock implements StockCountRepository {}

class _MockSyncController extends Mock implements StockCountSyncController {}

class _MockStore extends Mock implements Store {}

class _MockSessionBox extends Mock implements Box<StockCountSessionEntity> {}

class _MockItemBox extends Mock implements Box<StockCountItemEntity> {}

class _MockItemQueryBuilder extends Mock
    implements QueryBuilder<StockCountItemEntity> {}

class _MockItemQuery extends Mock implements Query<StockCountItemEntity> {}

class _FakeAtomicWriteCoordinator implements AtomicWriteCoordinator {
  @override
  bool get isActive => false;

  @override
  void afterCommit(void Function() callback) => callback();

  @override
  void afterCompletion(void Function() callback) => callback();

  @override
  Future<T> run<T>(Future<T> Function() action) => action();

  @override
  void stage({
    required void Function() sync,
    required Future<void> Function() async,
  }) {
    sync();
  }
}

/// Faithful in-memory [StockCountLocalDataSource] simulating ObjectBox queries,
/// case-insensitive lookups, sorting, and call counters for cache verification.
class _FakeLocalDataSource implements StockCountLocalDataSource {
  final Map<String, StockCountSessionEntity> _sessions = {};
  final Map<String, StockCountItemEntity> _items = {};
  int _nextId = 1;

  int listItemsMatchingCalls = 0;
  int listItemsPageCalls = 0;
  int putItemsCalls = 0;
  int lastPutItemsLength = 0;

  void resetCounts() {
    listItemsMatchingCalls = 0;
    listItemsPageCalls = 0;
    putItemsCalls = 0;
    lastPutItemsLength = 0;
  }

  @override
  Future<List<StockCountSessionEntity>> listVisibleSessions() async {
    final visible =
        _sessions.values
            .where((s) => s.syncState != SyncState.pendingDelete)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return visible;
  }

  @override
  Future<StockCountSessionEntity?> getByUuid(String uuid) async =>
      _sessions[uuid];

  @override
  Future<StockCountSessionEntity> putNewSession(
    StockCountSessionEntity entity,
  ) async {
    if (entity.id == 0) entity.id = _nextId++;
    entity.syncState = SyncState.pendingCreate;
    _sessions[entity.uuid] = entity;
    return entity;
  }

  @override
  Future<void> put(StockCountSessionEntity row) async {
    if (row.id == 0) row.id = _nextId++;
    _sessions[row.uuid] = row;
  }

  @override
  Future<void> hardDelete(StockCountSessionEntity row) async {
    _sessions.remove(row.uuid);
    await deleteItemsForSession(row.uuid);
  }

  @override
  Future<void> markSessionDeleted(String sessionUuid) async {
    final existing = _sessions[sessionUuid];
    if (existing == null) return;
    if (existing.syncState == SyncState.pendingCreate) {
      _sessions.remove(sessionUuid);
      await deleteItemsForSession(sessionUuid);
      return;
    }
    existing
      ..syncState = SyncState.pendingDelete
      ..updatedAt = DateTime.now().toUtc();
  }

  @override
  Future<List<StockCountSessionEntity>> listPending() async => _sessions.values
      .where((s) => s.syncState != SyncState.synced)
      .toList(growable: false);

  @override
  Future<List<StockCountItemEntity>> listItemsForSession(
    String sessionUuid,
  ) async {
    return _items.values.where((i) => i.sessionUuid == sessionUuid).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<List<StockCountItemEntity>> listItemsForSessions(
    List<String> sessionUuids,
  ) async {
    if (sessionUuids.isEmpty) return const [];
    final set = sessionUuids.toSet();
    return _items.values
        .where((i) => set.contains(i.sessionUuid))
        .toList(growable: false);
  }

  List<StockCountItemEntity> _queryMatching({
    required String sessionUuid,
    String query = '',
    StockItemsFilter filter = StockItemsFilter.all,
    bool positiveExpectedOnly = false,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  }) {
    final q = query.trim().toLowerCase();
    final filtered = _items.values.where((i) {
      if (i.sessionUuid != sessionUuid) return false;
      StockCountEntityMapper.populateComputedFields(i);
      switch (filter) {
        case StockItemsFilter.all:
          if (isCountedFilter != null && i.isCounted != isCountedFilter) {
            return false;
          }
        case StockItemsFilter.matched:
          if (i.varianceKindCode != StockVarianceKind.matched.index) {
            return false;
          }
        case StockItemsFilter.surplus:
          if (i.varianceKindCode != StockVarianceKind.surplus.index) {
            return false;
          }
        case StockItemsFilter.shortage:
          if (i.varianceKindCode != StockVarianceKind.shortage.index) {
            return false;
          }
        case StockItemsFilter.variance:
          if (i.varianceKindCode != StockVarianceKind.surplus.index &&
              i.varianceKindCode != StockVarianceKind.shortage.index) {
            return false;
          }
        case StockItemsFilter.counted:
          if (!i.isCounted) return false;
        case StockItemsFilter.uncounted:
          if (i.isCounted) return false;
        case StockItemsFilter.zeroExpected:
          if (i.expectedTotalUnits != 0) return false;
        case StockItemsFilter.negativeExpected:
          if (i.expectedTotalUnits >= 0) return false;
      }
      if (positiveExpectedOnly &&
          filter != StockItemsFilter.zeroExpected &&
          filter != StockItemsFilter.negativeExpected &&
          i.expectedTotalUnits <= 0) {
        return false;
      }
      if (q.isNotEmpty) {
        final match =
            i.name.toLowerCase().contains(q) ||
            i.sku.toLowerCase().contains(q) ||
            i.barcode.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    switch (sort) {
      case StockItemsSort.nameAsc:
        filtered.sort((a, b) => a.name.compareTo(b.name));
      case StockItemsSort.varianceDesc:
        filtered.sort((a, b) {
          final cmp = b.absVarianceUnits.compareTo(a.absVarianceUnits);
          return cmp != 0 ? cmp : a.nameNormalized.compareTo(b.nameNormalized);
        });
      case StockItemsSort.updatedDesc:
        filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case StockItemsSort.uncountedFirst:
        filtered.sort((a, b) {
          final cmp = (a.isCounted ? 1 : 0).compareTo(b.isCounted ? 1 : 0);
          return cmp != 0 ? cmp : a.name.compareTo(b.name);
        });
    }
    return filtered;
  }

  @override
  Future<List<StockCountItemEntity>> listItemsMatching({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  }) async {
    listItemsMatchingCalls++;
    return _queryMatching(
      sessionUuid: sessionUuid,
      query: query,
      filter: filter,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
  }

  @override
  Future<({List<StockCountItemEntity> items, int totalCount})> listItemsPage({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool positiveExpectedOnly = false,
    bool includeTotalCount = true,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  }) async {
    listItemsPageCalls++;
    final all = _queryMatching(
      sessionUuid: sessionUuid,
      query: query,
      filter: filter,
      positiveExpectedOnly: positiveExpectedOnly,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
    final slice = all.skip(offset).take(limit).toList(growable: false);
    return (items: slice, totalCount: all.length);
  }

  @override
  Future<StockCountItemEntity?> findFirstUncountedItem(
    String sessionUuid,
  ) async {
    final uncounted =
        _items.values
            .where((i) => i.sessionUuid == sessionUuid && !i.isCounted)
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return uncounted.isEmpty ? null : uncounted.first;
  }

  @override
  Future<List<StockCountItemEntity>> findItemsByKeys(
    String sessionUuid,
    List<String> sessionBarcodeKeys,
    List<String> sessionSkuKeys,
  ) async {
    final bSet = sessionBarcodeKeys.toSet();
    final sSet = sessionSkuKeys.toSet();
    return _items.values
        .where(
          (i) =>
              i.sessionUuid == sessionUuid &&
              (bSet.contains(
                    StockCountEntityMapper.buildSessionCodeKey(
                      sessionUuid,
                      i.barcode,
                    ),
                  ) ||
                  sSet.contains(
                    StockCountEntityMapper.buildSessionCodeKey(
                      sessionUuid,
                      i.sku,
                    ),
                  )),
        )
        .toList(growable: false);
  }

  @override
  Future<StockCountItemEntity?> getItemByUuid(String itemUuid) async =>
      _items[itemUuid];

  @override
  Future<StockCountItemEntity?> findItemByBarcode(
    String sessionUuid,
    String barcode,
  ) async {
    final target = barcode.toLowerCase();
    for (final item in _items.values) {
      if (item.sessionUuid == sessionUuid &&
          item.barcode.toLowerCase() == target) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<StockCountItemEntity?> findItemBySku(
    String sessionUuid,
    String sku,
  ) async {
    final target = sku.toLowerCase();
    for (final item in _items.values) {
      if (item.sessionUuid == sessionUuid && item.sku.toLowerCase() == target) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<StockCountItemEntity?> findItemByCode(
    String sessionUuid,
    String code,
  ) async =>
      await findItemByBarcode(sessionUuid, code) ??
      await findItemBySku(sessionUuid, code);

  @override
  Future<StockCountItemEntity> putItem(StockCountItemEntity entity) async {
    if (entity.id == 0) entity.id = _nextId++;
    _items[entity.uuid] = entity;
    return entity;
  }

  @override
  Future<void> putItems(List<StockCountItemEntity> entities) async {
    putItemsCalls++;
    lastPutItemsLength = entities.length;
    for (final entity in entities) {
      if (entity.id == 0) entity.id = _nextId++;
      _items[entity.uuid] = entity;
    }
  }

  @override
  Future<StockCountSessionEntity> materializeSessionCounters(
    StockCountSessionEntity session,
  ) async {
    final sessionItems = await listItemsForSession(session.uuid);
    final domain = StockCountEntityMapper.sessionToDomain(
      session,
      items: sessionItems,
    );
    session
      ..totalItemsCount = domain.totalItems
      ..countedItemsCount = domain.countedItems
      ..matchedItemsCount = domain.matchedItems
      ..surplusItemsCount = domain.surplusItems
      ..shortageItemsCount = domain.shortageItems
      ..zeroExpectedItemsCount = domain.zeroExpectedItems
      ..negativeExpectedItemsCount = domain.negativeExpectedItems
      ..countersVersion = 2;
    return session;
  }

  @override
  Future<void> deleteItemsForSession(String sessionUuid) async {
    _items.removeWhere((_, item) => item.sessionUuid == sessionUuid);
  }
}

class _DelayedListLocalDataSource implements StockCountLocalDataSource {
  _DelayedListLocalDataSource(this._inner, this._delay);

  final _FakeLocalDataSource _inner;
  final Future<void> _delay;

  @override
  Future<List<StockCountItemEntity>> listItemsMatching({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  }) async {
    await _delay;
    return _inner.listItemsMatching(
      sessionUuid: sessionUuid,
      query: query,
      searchScope: searchScope,
      filter: filter,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
  }

  @override
  Future<({List<StockCountItemEntity> items, int totalCount})> listItemsPage({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool positiveExpectedOnly = false,
    bool includeTotalCount = true,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  }) async {
    await _delay;
    return _inner.listItemsPage(
      sessionUuid: sessionUuid,
      query: query,
      searchScope: searchScope,
      filter: filter,
      positiveExpectedOnly: positiveExpectedOnly,
      includeTotalCount: includeTotalCount,
      isCountedFilter: isCountedFilter,
      sort: sort,
      offset: offset,
      limit: limit,
    );
  }

  @override
  Future<StockCountItemEntity?> findFirstUncountedItem(String sessionUuid) =>
      _inner.findFirstUncountedItem(sessionUuid);

  @override
  Future<List<StockCountItemEntity>> findItemsByKeys(
    String sessionUuid,
    List<String> sessionBarcodeKeys,
    List<String> sessionSkuKeys,
  ) => _inner.findItemsByKeys(sessionUuid, sessionBarcodeKeys, sessionSkuKeys);

  @override
  Future<StockCountSessionEntity> materializeSessionCounters(
    StockCountSessionEntity session,
  ) => _inner.materializeSessionCounters(session);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Function.apply(_innerNoSuchMethod, [invocation]);

  @override
  Future<StockCountSessionEntity?> getByUuid(String uuid) =>
      _inner.getByUuid(uuid);

  @override
  Future<StockCountItemEntity?> findItemByBarcode(
    String sessionUuid,
    String barcode,
  ) => _inner.findItemByBarcode(sessionUuid, barcode);

  @override
  Future<StockCountItemEntity?> findItemBySku(
    String sessionUuid,
    String sku,
  ) => _inner.findItemBySku(sessionUuid, sku);

  @override
  Future<StockCountItemEntity?> findItemByCode(
    String sessionUuid,
    String code,
  ) => _inner.findItemByCode(sessionUuid, code);

  @override
  Future<StockCountItemEntity> putItem(StockCountItemEntity entity) =>
      _inner.putItem(entity);

  @override
  Future<void> put(StockCountSessionEntity row) => _inner.put(row);

  dynamic _innerNoSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  final now = DateTime.utc(2026, 4, 1);

  setUpAll(() {
    registerFallbackValue(StockItemsFilter.all);
    registerFallbackValue(StockItemsSort.nameAsc);
    registerFallbackValue(StockCountItemEntity_.name);
    registerFallbackValue(StockCountItemEntity_.isCounted);
    registerFallbackValue(StockCountItemEntity_.sessionUuid.equals(''));
    registerFallbackValue(
      const CreateStockSessionInput(title: 't', warehouseName: 'w'),
    );
    registerFallbackValue(
      const StockCountItemInput(
        sessionId: 's1',
        sku: 'SKU',
        barcode: '111',
        name: 'Item',
      ),
    );
  });

  group('StockCountEntityMapper.sessionToDomain', () {
    test(
      'counts counted, matched, and discrepancy accurately across 3-tier UOMs with carry-over',
      () {
        final sessionEntity = StockCountSessionEntity(
          uuid: 's-uom',
          title: 'UOM Audit',
          warehouseName: 'WH-1',
          statusCode: StockCountStatus.inProgress.code,
          createdAt: now,
          updatedAt: now,
        );

        final items = [
          // Matched via 3-tier carry-over:
          // sf=4, af=3 => perMain=12.
          // Expected: 1*12 + 2*3 + 2 = 20.
          // Counted (non-normalized): 0*12 + 5*3 + 5 = 20 => matched!
          StockCountItemEntity(
            uuid: 'i1',
            sessionUuid: 's-uom',
            sku: 'SKU-1',
            barcode: '111',
            name: 'Carry Match',
            subUnitFactor: 4,
            analyticalUnitFactor: 3,
            expectedMainQty: 1,
            expectedSubQty: 2,
            expectedAnalyticalQty: 2,
            countedMainQty: 0,
            countedSubQty: 5,
            countedAnalyticalQty: 5,
            isCounted: true,
            updatedAt: now,
          ),
          // Discrepancy (surplus of 1 analytical unit):
          // sf=6, af=2 => perMain=12. Expected: 12. Counted: 6*2 + 1 = 13.
          StockCountItemEntity(
            uuid: 'i2',
            sessionUuid: 's-uom',
            sku: 'SKU-2',
            barcode: '222',
            name: 'Surplus Item',
            subUnitFactor: 6,
            analyticalUnitFactor: 2,
            expectedMainQty: 1,
            countedSubQty: 6,
            countedAnalyticalQty: 1,
            isCounted: true,
            updatedAt: now,
          ),
          // Discrepancy (shortage) with zero/negative unit factors clamped to 1:
          StockCountItemEntity(
            uuid: 'i3',
            sessionUuid: 's-uom',
            sku: 'SKU-3',
            barcode: '333',
            name: 'Shortage Item',
            subUnitFactor: 0,
            analyticalUnitFactor: -3,
            expectedMainQty: 2,
            expectedSubQty: 1,
            expectedAnalyticalQty: 1,
            countedMainQty: 3,
            isCounted: true,
            updatedAt: now,
          ),
          // Uncounted item must not increment counted/matched/discrepancy.
          StockCountItemEntity(
            uuid: 'i4',
            sessionUuid: 's-uom',
            sku: 'SKU-4',
            barcode: '444',
            name: 'Uncounted Item',
            subUnitFactor: 4,
            analyticalUnitFactor: 3,
            expectedMainQty: 2,
            countedMainQty: 2,
            isCounted: false,
            updatedAt: now,
          ),
        ];

        final domain = StockCountEntityMapper.sessionToDomain(
          sessionEntity,
          items: items,
        );
        expect(domain.totalItems, 4);
        expect(domain.countedItems, 3);
        expect(domain.matchedItems, 1);
        expect(domain.discrepancyItems, 2);
      },
    );
  });

  group('ObjectBoxStockCountDataSource query & delete contracts', () {
    late _MockStore store;
    late _MockSessionBox sessionBox;
    late _MockItemBox itemBox;
    late _MockItemQueryBuilder queryBuilder;
    late _MockItemQuery query;
    late ObjectBoxStockCountDataSource dataSource;

    setUp(() {
      store = _MockStore();
      sessionBox = _MockSessionBox();
      itemBox = _MockItemBox();
      queryBuilder = _MockItemQueryBuilder();
      query = _MockItemQuery();

      when(() => store.box<StockCountSessionEntity>()).thenReturn(sessionBox);
      when(() => store.box<StockCountItemEntity>()).thenReturn(itemBox);
      when(() => itemBox.query(any())).thenReturn(queryBuilder);
      when(
        () => queryBuilder.order<String>(
          any(),
          flags: any(named: 'flags'),
        ),
      ).thenReturn(queryBuilder);
      when(
        () => queryBuilder.order<bool>(
          any(),
          flags: any(named: 'flags'),
        ),
      ).thenReturn(queryBuilder);
      when(() => queryBuilder.build()).thenReturn(query);
      when(() => query.close()).thenReturn(null);

      dataSource = ObjectBoxStockCountDataSource(store);
    });

    test(
      'listItemsMatching runs a single query.findAsync() without chunked offset loops and closes query',
      () async {
        final entities = List.generate(
          120,
          (i) => StockCountItemEntity(
            uuid: 'u$i',
            sessionUuid: 's1',
            sku: 'SKU-$i',
            barcode: 'BAR-$i',
            name: 'Item $i',
            updatedAt: now,
          ),
        );
        when(() => query.findAsync()).thenAnswer((_) async => entities);

        final res = await dataSource.listItemsMatching(
          sessionUuid: 's1',
          sort: StockItemsSort.uncountedFirst,
        );

        expect(res.length, 120);
        verify(() => query.findAsync()).called(1);
        verifyNever(() => query.offset = any());
        verifyNever(() => query.limit = any());
        verify(() => query.close()).called(1);
      },
    );

    test(
      'listItemsPage sets offset/limit, returns totalCount, and closes query',
      () async {
        final entities = [
          StockCountItemEntity(
            uuid: 'u1',
            sessionUuid: 's1',
            sku: 'SKU-1',
            barcode: 'BAR-1',
            name: 'Item 1',
            updatedAt: now,
          ),
        ];
        when(() => query.count()).thenReturn(42);
        when(() => query.findAsync()).thenAnswer((_) async => entities);

        final page0 = await dataSource.listItemsPage(
          sessionUuid: 's1',
          offset: 0,
          limit: 20,
        );

        expect(page0.totalCount, 42);
        expect(page0.items, entities);
        verify(() => query.offset = 0).called(1);
        verify(() => query.limit = 20).called(1);
        verify(() => query.close()).called(1);

        // Subsequent page (offset > 0) skips synchronous count() scan.
        final pageNext = await dataSource.listItemsPage(
          sessionUuid: 's1',
          offset: 10,
          limit: 20,
        );
        expect(pageNext.items, entities);
        verify(() => query.offset = 10).called(1);
        verify(() => query.limit = 21).called(1);
        verify(() => query.count()).called(1);
      },
    );

    test(
      'deleteItemsForSession removes items in bounded chunks via findIdsAsync() and closes query even on error',
      () async {
        var calls = 0;
        when(() => query.findIdsAsync()).thenAnswer((_) async {
          calls++;
          return calls == 1 ? [1, 2, 3] : <int>[];
        });
        when(() => itemBox.removeManyAsync(any())).thenAnswer((_) async => 3);

        await dataSource.deleteItemsForSession('s1');

        verify(() => query.findIdsAsync()).called(2);
        verify(() => itemBox.removeManyAsync([1, 2, 3])).called(1);
        verifyNever(() => query.findAsync());
        verify(() => query.close()).called(2);

        // Ensure query.close() still runs in finally if findIdsAsync throws.
        when(() => query.findIdsAsync()).thenThrow(StateError('remove failed'));
        await expectLater(
          () => dataSource.deleteItemsForSession('s1'),
          throwsStateError,
        );
        verify(() => query.close()).called(1);
      },
    );
  });

  group('StockCountRepositoryImpl', () {
    late _FakeLocalDataSource local;
    late _FakeAtomicWriteCoordinator atomic;
    late StockCountRepositoryImpl repo;

    setUp(() {
      local = _FakeLocalDataSource();
      atomic = _FakeAtomicWriteCoordinator();
      repo = StockCountRepositoryImpl(local, atomic);
    });

    test(
      'findItemByBarcode/Sku match case-insensitively and deleteItemsForSession leaves no stale items',
      () async {
        final s1 = await repo.createSession(
          const CreateStockSessionInput(title: 'S1', warehouseName: 'WH'),
        );
        final s2 = await repo.createSession(
          const CreateStockSessionInput(title: 'S2', warehouseName: 'WH'),
        );

        await repo.upsertItem(
          StockCountItemInput(
            sessionId: s1.id,
            sku: 'AbC-Sku-100',
            barcode: 'Bar-XyZ-999',
            name: 'Alpha',
            expectedMainQty: 5,
          ),
        );
        await repo.upsertItem(
          StockCountItemInput(
            sessionId: s2.id,
            sku: 'KEEP-1',
            barcode: 'KEEP-BAR',
            name: 'Beta',
            expectedMainQty: 3,
          ),
        );

        final scannedByBar = await repo.recordCountByBarcode(
          sessionId: s1.id,
          barcode: 'bar-xyz-999',
          delta: 2,
        );
        expect(scannedByBar?.name, 'Alpha');
        expect(scannedByBar?.countedBreakdown.main, 2);

        final scannedBySku = await repo.recordCountByBarcode(
          sessionId: s1.id,
          barcode: 'abc-sku-100',
          delta: 1,
        );
        expect(scannedBySku?.countedBreakdown.main, 3);

        await local.deleteItemsForSession(s1.id);
        expect(await repo.listItems(s1.id), isEmpty);
        expect((await repo.listItems(s2.id)).map((e) => e.sku), ['KEEP-1']);
      },
    );

    test(
      'importItems and applyBatchCounts deduplicate and batch-persist items cleanly',
      () async {
        final session = await repo.createSession(
          const CreateStockSessionInput(title: 'Batch', warehouseName: 'WH'),
        );

        await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'SKU-1',
            barcode: 'BAR-1',
            name: 'Milk',
            subUnitFactor: 10,
            expectedMainQty: 5,
          ),
        );

        local.resetCounts();
        final importedCount = await repo.importItems(
          sessionId: session.id,
          items: [
            // Matches existing by case-insensitive barcode.
            StockCountItemInput(
              sessionId: session.id,
              sku: 'sku-1',
              barcode: 'bar-1',
              name: 'Milk Updated',
              subUnitFactor: 10,
              expectedMainQty: 6,
            ),
            // Duplicate within the same import batch (deduplicated in toSaveByUuid).
            StockCountItemInput(
              sessionId: session.id,
              sku: 'SKU-2',
              barcode: 'BAR-2',
              name: 'Juice v1',
              expectedMainQty: 2,
            ),
            StockCountItemInput(
              sessionId: session.id,
              sku: 'sku-2',
              barcode: 'bar-2',
              name: 'Juice v2',
              expectedMainQty: 4,
            ),
          ],
        );

        expect(importedCount, 2);
        expect(local.putItemsCalls, 1);
        expect(local.lastPutItemsLength, 2);
        final allAfterImport = await repo.listItems(session.id);
        expect(allAfterImport.length, 2);
        expect(
          allAfterImport.firstWhere((i) => i.sku == 'SKU-2').name,
          'Juice v2',
        );

        local.resetCounts();
        final applied = await repo.applyBatchCounts(
          sessionId: session.id,
          barcodeDeltas: {
            'bar-1': 2,
            'sku-2': 3,
            'NEW-999': 4,
          },
        );
        expect(applied, 3);
        expect(local.putItemsCalls, 1);
        expect(local.lastPutItemsLength, 3);

        final allAfterBatch = await repo.listItems(session.id);
        expect(allAfterBatch.length, 3);
        expect(
          allAfterBatch
              .firstWhere((i) => i.sku == 'SKU-1')
              .countedBreakdown
              .main,
          2,
        );
        expect(
          allAfterBatch
              .firstWhere((i) => i.sku == 'SKU-2')
              .countedBreakdown
              .main,
          3,
        );
        expect(
          allAfterBatch
              .firstWhere((i) => i.sku == 'NEW-999')
              .countedBreakdown
              .main,
          4,
        );
      },
    );

    test(
      'listItemsPage paginates matched/variance/varianceDesc, hits cache on offset > 0, and invalidates cache after every mutation',
      () async {
        final s1 = await repo.createSession(
          const CreateStockSessionInput(title: 'Cache 1', warehouseName: 'WH'),
        );
        final s2 = await repo.createSession(
          const CreateStockSessionInput(title: 'Cache 2', warehouseName: 'WH'),
        );

        await repo.importItems(
          sessionId: s1.id,
          items: [
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'M1',
              barcode: 'M1',
              name: 'Match A',
              expectedMainQty: 5,
              countedMainQty: 5,
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'M2',
              barcode: 'M2',
              name: 'Match B',
              subUnitFactor: 4,
              expectedMainQty: 1,
              countedSubQty: 4, // normalized == 1 main -> matched
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'V1',
              barcode: 'V1',
              name: 'Var Small',
              expectedMainQty: 5,
              countedMainQty: 4, // abs diff 1
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'V2',
              barcode: 'V2',
              name: 'Var Large',
              expectedMainQty: 2,
              countedMainQty: 7, // abs diff 5
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'V3',
              barcode: 'V3',
              name: 'Var Mid',
              expectedMainQty: 10,
              countedMainQty: 7, // abs diff 3
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'U1',
              barcode: 'U1',
              name: 'Uncounted',
              expectedMainQty: 3,
            ),
          ],
        );
        await repo.importItems(
          sessionId: s2.id,
          items: [
            StockCountItemInput(
              sessionId: s2.id,
              sku: 'S2V1',
              barcode: 'S2V1',
              name: 'S2 Var',
              expectedMainQty: 4,
              countedMainQty: 1,
              isCounted: true,
            ),
          ],
        );

        // 1) Matched filter pagination delegates directly to indexed local store
        local.resetCounts();
        final matchedPage1 = await repo.listItemsPage(
          sessionId: s1.id,
          filter: StockItemsFilter.matched,
          offset: 0,
          limit: 1,
        );
        expect(matchedPage1.totalMatching, 2);
        expect(matchedPage1.hasMore, isTrue);
        expect(matchedPage1.items.map((e) => e.sku), ['M1']);
        expect(local.listItemsMatchingCalls, 0);
        expect(local.listItemsPageCalls, 1);

        final matchedPage2 = await repo.listItemsPage(
          sessionId: s1.id,
          filter: StockItemsFilter.matched,
          offset: 1,
          limit: 1,
        );
        expect(matchedPage2.totalMatching, 2);
        expect(matchedPage2.hasMore, isFalse);
        expect(matchedPage2.items.map((e) => e.sku), ['M2']);
        expect(local.listItemsMatchingCalls, 0);
        expect(local.listItemsPageCalls, 2);

        // 2) Variance + varianceDesc sort pagination without unbounded cache
        local.resetCounts();
        final varPage1 = await repo.listItemsPage(
          sessionId: s1.id,
          filter: StockItemsFilter.variance,
          sort: StockItemsSort.varianceDesc,
          offset: 0,
          limit: 2,
        );
        expect(varPage1.totalMatching, 3);
        expect(varPage1.hasMore, isTrue);
        expect(varPage1.items.map((e) => e.sku), ['V2', 'V3']);
        expect(local.listItemsMatchingCalls, 0);
        expect(local.listItemsPageCalls, 1);

        final varPage2 = await repo.listItemsPage(
          sessionId: s1.id,
          filter: StockItemsFilter.variance,
          sort: StockItemsSort.varianceDesc,
          offset: 2,
          limit: 2,
        );
        expect(varPage2.totalMatching, 3);
        expect(varPage2.hasMore, isFalse);
        expect(varPage2.items.map((e) => e.sku), ['V1']);
        expect(local.listItemsMatchingCalls, 0);
        expect(local.listItemsPageCalls, 2);

        Future<void> expectPageFetched() async {
          local.resetCounts();
          await repo.listItemsPage(
            sessionId: s1.id,
            filter: StockItemsFilter.variance,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.varianceDesc,
            offset: 0,
            limit: 2,
          );
          expect(local.listItemsMatchingCalls, 0);
          expect(local.listItemsPageCalls, 1);
        }

        // Mutation 1: upsertItem
        final upserted = await repo.upsertItem(
          StockCountItemInput(
            sessionId: s1.id,
            sku: 'V4',
            barcode: 'V4',
            name: 'Var Added',
            expectedMainQty: 5,
            countedMainQty: 6,
            isCounted: true,
          ),
        );
        await expectPageFetched();

        // Mutation 2: recordCountByBarcode
        await repo.recordCountByBarcode(
          sessionId: s1.id,
          barcode: 'V4',
          delta: 1,
        );
        await expectPageFetched();

        // Mutation 3: setItemCountedBreakdown
        await repo.setItemCountedBreakdown(
          itemId: upserted.id,
          mainQty: 8,
          subQty: 0,
          analyticalQty: 0,
        );
        await expectPageFetched();

        // Mutation 4: linkBarcodeToItem
        await repo.linkBarcodeToItem(itemId: upserted.id, barcode: 'V4-LINKED');
        await expectPageFetched();

        // Mutation 5: applyBatchCounts
        await repo.applyBatchCounts(
          sessionId: s1.id,
          barcodeDeltas: {'V4-LINKED': 1},
        );
        await expectPageFetched();

        // Mutation 6: importItems
        await repo.importItems(
          sessionId: s1.id,
          items: [
            StockCountItemInput(
              sessionId: s1.id,
              sku: 'V5',
              barcode: 'V5',
              name: 'Var Imported',
              expectedMainQty: 1,
              countedMainQty: 2,
              isCounted: true,
            ),
          ],
        );
        await expectPageFetched();

        // Mutation 7: finalizeSession
        await repo.finalizeSession(s1.id);
        await expectPageFetched();

        // Mutation 8: deleteSession (check on s2)
        await repo.listItemsPage(
          sessionId: s2.id,
          filter: StockItemsFilter.variance,
          offset: 0,
          limit: 10,
        );
        local.resetCounts();
        await repo.listItemsPage(
          sessionId: s2.id,
          filter: StockItemsFilter.variance,
          offset: 0,
          limit: 10,
        );
        expect(local.listItemsPageCalls, 1);

        await repo.deleteSession(s2.id);
        await repo.listItemsPage(
          sessionId: s2.id,
          filter: StockItemsFilter.variance,
          offset: 0,
          limit: 10,
        );
        expect(local.listItemsPageCalls, 2);
      },
    );

    test(
      'varianceDesc tie-breaks case-insensitively, cache epoch prevents stale population across concurrent write, and recordCountByBarcode trims whitespace',
      () async {
        final s = await repo.createSession(
          const CreateStockSessionInput(title: 'Probe', warehouseName: 'WH'),
        );
        await repo.importItems(
          sessionId: s.id,
          items: [
            StockCountItemInput(
              sessionId: s.id,
              sku: 'SKU-B',
              barcode: 'BAR-B',
              name: 'Banana',
              expectedMainQty: 5,
              countedMainQty: 3, // abs variance 2
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s.id,
              sku: 'SKU-A',
              barcode: 'BAR-A',
              name: 'apple',
              expectedMainQty: 5,
              countedMainQty: 7, // abs variance 2
              isCounted: true,
            ),
            StockCountItemInput(
              sessionId: s.id,
              sku: 'SKU-C',
              barcode: 'BAR-C',
              name: 'cherry',
              expectedMainQty: 5,
              countedMainQty: 3, // abs variance 2
              isCounted: true,
            ),
          ],
        );

        // Probe 1: case-insensitive tie-breaking under varianceDesc.
        final page = await repo.listItemsPage(
          sessionId: s.id,
          filter: StockItemsFilter.variance,
          sort: StockItemsSort.varianceDesc,
          offset: 0,
          limit: 10,
        );
        expect(page.items.map((e) => e.name), ['apple', 'Banana', 'cherry']);

        // Finding 6: blank barcode returns null without touching session, padded barcode matches trimmed item.
        expect(
          await repo.recordCountByBarcode(
            sessionId: s.id,
            barcode: '   ',
            delta: 1,
          ),
          isNull,
        );
        final trimmedHit = await repo.recordCountByBarcode(
          sessionId: s.id,
          barcode: '  bar-a  ',
          delta: 1,
        );
        expect(trimmedHit?.sku, 'SKU-A');
        expect(trimmedHit?.countedBreakdown.main, 8);

        // Probe 2a: stale in-flight listItemsPage must not populate cache after concurrent mutation.
        final gate = Completer<void>();
        final delayedRepo = StockCountRepositoryImpl(
          _DelayedListLocalDataSource(local, gate.future),
          atomic,
        );
        final staleReadFuture = delayedRepo.listItemsPage(
          sessionId: s.id,
          filter: StockItemsFilter.variance,
          sort: StockItemsSort.varianceDesc,
          offset: 0,
          limit: 10,
        );
        await Future<void>.delayed(Duration.zero);

        await delayedRepo.recordCountByBarcode(
          sessionId: s.id,
          barcode: 'BAR-B',
          delta: 2, // Banana now matches expected (5) -> leaves variance filter
        );
        gate.complete();
        await staleReadFuture;

        final freshPage = await delayedRepo.listItemsPage(
          sessionId: s.id,
          filter: StockItemsFilter.variance,
          sort: StockItemsSort.varianceDesc,
          offset: 0,
          limit: 10,
        );
        expect(freshPage.items.map((e) => e.sku), ['SKU-A', 'SKU-C']);
      },
    );
  });

  group('CompareStockSessionsUseCase & MergeStockSessionsUseCase', () {
    final sessionA = StockCountSession(
      id: 'sa',
      title: 'Session A',
      warehouseName: 'WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );
    final sessionB = StockCountSession(
      id: 'sb',
      title: 'Session B',
      warehouseName: 'WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );

    test(
      'CompareStockSessionsUseCase fetches concurrently and sorts names case-insensitively within priority',
      () async {
        final repo = _MockRepo();
        final useCase = CompareStockSessionsUseCase(repo);

        final gateA = Completer<StockCountSession?>();
        final gateB = Completer<StockCountSession?>();
        final gateItemsA = Completer<List<StockCountItem>>();
        final gateItemsB = Completer<List<StockCountItem>>();
        var callsStarted = 0;

        when(() => repo.getSession('sa')).thenAnswer((_) {
          callsStarted++;
          return gateA.future;
        });
        when(() => repo.getSession('sb')).thenAnswer((_) {
          callsStarted++;
          return gateB.future;
        });
        when(() => repo.listItems('sa')).thenAnswer((_) {
          callsStarted++;
          return gateItemsA.future;
        });
        when(() => repo.listItems('sb')).thenAnswer((_) {
          callsStarted++;
          return gateItemsB.future;
        });

        final future = useCase(
          const CompareStockSessionsParams(sessionIdA: 'sa', sessionIdB: 'sb'),
        );
        await Future<void>.delayed(Duration.zero);
        expect(callsStarted, 2);

        gateA.complete(sessionA);
        gateB.complete(sessionB);
        await Future<void>.delayed(Duration.zero);
        expect(callsStarted, 4);
        gateItemsA.complete([
          StockCountItem(
            id: 'a1',
            sessionId: 'sa',
            sku: 'SKU-B',
            barcode: '2',
            name: 'Banana',
            countedBreakdown: const StockQuantityBreakdown(main: 5),
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItem(
            id: 'a2',
            sessionId: 'sa',
            sku: 'SKU-A',
            barcode: '1',
            name: 'apple',
            countedBreakdown: const StockQuantityBreakdown(main: 5),
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItem(
            id: 'a3',
            sessionId: 'sa',
            sku: 'SKU-C',
            barcode: '3',
            name: 'cherry',
            countedBreakdown: const StockQuantityBreakdown(main: 5),
            isCounted: true,
            updatedAt: now,
          ),
        ]);
        gateItemsB.complete([
          StockCountItem(
            id: 'b1',
            sessionId: 'sb',
            sku: 'SKU-B',
            barcode: '2',
            name: 'Banana',
            countedBreakdown: const StockQuantityBreakdown(main: 1),
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItem(
            id: 'b2',
            sessionId: 'sb',
            sku: 'SKU-A',
            barcode: '1',
            name: 'apple',
            countedBreakdown: const StockQuantityBreakdown(main: 1),
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItem(
            id: 'b3',
            sessionId: 'sb',
            sku: 'SKU-C',
            barcode: '3',
            name: 'cherry',
            countedBreakdown: const StockQuantityBreakdown(main: 1),
            isCounted: true,
            updatedAt: now,
          ),
        ]);

        final res = await future;
        expect(res, isA<Ok<StockComparisonReport>>());
        final report = (res as Ok<StockComparisonReport>).value;
        expect(report.rows.map((r) => r.name), ['apple', 'Banana', 'cherry']);
      },
    );

    test(
      'MergeStockSessionsUseCase validates and loads all sources before creating target session',
      () async {
        final repo = _MockRepo();
        final useCase = MergeStockSessionsUseCase(repo);

        // 1) Empty title/warehouse fails before touching repository.
        final invalidRes = await useCase(
          const MergeStockSessionsParams(
            sessionIds: ['sa', 'sb'],
            title: '   ',
            warehouseName: 'WH',
          ),
        );
        expect(invalidRes, isA<Err<StockCountMergeResult>>());
        verifyNever(() => repo.createSession(any()));

        // 2) Missing source session fails before creating any target session.
        when(() => repo.getSession('sa')).thenAnswer((_) async => sessionA);
        when(() => repo.getSession('sb')).thenAnswer((_) async => null);
        when(() => repo.listItems('sa')).thenAnswer((_) async => const []);
        when(() => repo.listItems('sb')).thenAnswer((_) async => const []);

        final missingRes = await useCase(
          const MergeStockSessionsParams(
            sessionIds: ['sa', 'sb'],
            title: 'Merged',
            warehouseName: 'WH',
          ),
        );
        expect(missingRes, isA<Err<StockCountMergeResult>>());
        verifyNever(() => repo.createSession(any()));

        // 3) Failing source listItems fails before creating any target session.
        when(() => repo.getSession('sb')).thenAnswer((_) async => sessionB);
        when(() => repo.listItems('sb')).thenThrow(StateError('read error'));

        final readErrRes = await useCase(
          const MergeStockSessionsParams(
            sessionIds: ['sa', 'sb'],
            title: 'Merged',
            warehouseName: 'WH',
          ),
        );
        expect(readErrRes, isA<Err<StockCountMergeResult>>());
        verifyNever(() => repo.createSession(any()));
      },
    );
  });

  group('StockSessionsBloc regressions', () {
    late _MockRepo repo;
    late _MockSyncController sync;
    late StreamController<SyncStatus> syncStreamCtrl;

    final sActive = StockCountSession(
      id: 's1',
      title: 'Beta Audit',
      warehouseName: 'North WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );
    final sCompleted = StockCountSession(
      id: 's2',
      title: 'Alpha Audit',
      warehouseName: 'South WH',
      status: StockCountStatus.completed,
      createdAt: now,
      updatedAt: now.subtract(const Duration(hours: 1)),
    );

    setUp(() {
      repo = _MockRepo();
      sync = _MockSyncController();
      syncStreamCtrl = StreamController<SyncStatus>.broadcast();
      when(() => sync.statusStream).thenAnswer((_) => syncStreamCtrl.stream);
      when(() => sync.statusNow).thenReturn(SyncStatus.idle);
      when(
        () => repo.listSessions(),
      ).thenAnswer((_) async => [sActive, sCompleted]);
    });

    tearDown(() async {
      await syncStreamCtrl.close();
    });

    StockSessionsBloc buildBloc() => StockSessionsBloc(
      ListStockSessionsUseCase(repo),
      CreateStockSessionUseCase(repo),
      DeleteStockSessionUseCase(repo),
      MergeStockSessionsUseCase(repo),
      sync,
    );

    test(
      'StockSessionsResetFilters resets searchQuery, filter, and sort atomically',
      () async {
        final bloc = buildBloc();
        bloc.add(const StockSessionsLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(
          const StockSessionsFilterChanged(StockSessionsFilter.completed),
        );
        bloc.add(const StockSessionsSortChanged(StockSessionsSort.titleAsc));
        bloc.add(const StockSessionsSearchChanged('alpha'));
        await Future<void>.delayed(const Duration(milliseconds: 220));

        var loaded = bloc.state as StockSessionsLoaded;
        expect(loaded.searchQuery, 'alpha');
        expect(loaded.filter, StockSessionsFilter.completed);
        expect(loaded.sort, StockSessionsSort.titleAsc);
        expect(loaded.visibleSessions.map((s) => s.id), ['s2']);

        final emitted = <StockSessionsState>[];
        final sub = bloc.stream.listen(emitted.add);

        bloc.add(const StockSessionsResetFilters());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(emitted.length, 1);
        loaded = bloc.state as StockSessionsLoaded;
        expect(loaded.searchQuery, '');
        expect(loaded.filter, StockSessionsFilter.all);
        expect(loaded.sort, StockSessionsSort.recentFirst);
        expect(loaded.visibleSessions.map((s) => s.id), ['s1', 's2']);

        bloc.add(const StockSessionsResetFilters());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emitted.length, 1);

        await sub.cancel();
        await bloc.close();
      },
    );

    test(
      'StockSessionsResetFilters during pending debounced StockSessionsSearchChanged cancels stale search even from default state',
      () async {
        final bloc = buildBloc();
        bloc.add(const StockSessionsLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final emitted = <StockSessionsState>[];
        final sub = bloc.stream.listen(emitted.add);

        // Dispatch debounced search from default state, then reset before 180ms completes.
        bloc.add(const StockSessionsSearchChanged('alpha'));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        bloc.add(const StockSessionsResetFilters());
        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(emitted, isEmpty);
        final loaded = bloc.state as StockSessionsLoaded;
        expect(loaded.searchQuery, '');
        expect(loaded.filter, StockSessionsFilter.all);
        expect(loaded.sort, StockSessionsSort.recentFirst);

        // Also verify reset when filter was non-default cancels pending debounced search.
        bloc.add(
          const StockSessionsFilterChanged(StockSessionsFilter.completed),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const StockSessionsSearchChanged('alpha'));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        bloc.add(const StockSessionsResetFilters());
        await Future<void>.delayed(const Duration(milliseconds: 200));

        final afterNonDefaultReset = bloc.state as StockSessionsLoaded;
        expect(afterNonDefaultReset.searchQuery, '');
        expect(afterNonDefaultReset.filter, StockSessionsFilter.all);
        expect(afterNonDefaultReset.sort, StockSessionsSort.recentFirst);

        await sub.cancel();
        await bloc.close();
      },
    );

    test(
      'StockSessionsLoadRequested completes completer in finally on both Ok and Err',
      () async {
        final bloc = buildBloc();

        final okCompleter = Completer<void>();
        bloc.add(StockSessionsLoadRequested(completer: okCompleter));
        await okCompleter.future.timeout(const Duration(seconds: 1));
        expect(bloc.state, isA<StockSessionsLoaded>());

        when(() => repo.listSessions()).thenThrow(StateError('network down'));
        final errCompleter = Completer<void>();
        bloc.add(StockSessionsLoadRequested(completer: errCompleter));
        await errCompleter.future.timeout(const Duration(seconds: 1));
        expect(
          (bloc.state as StockSessionsLoaded).effect,
          isA<StockSessionsErrorEffect>(),
        );

        await bloc.close();
      },
    );

    test(
      'StockSessionsSearchChanged debounces non-empty queries, clears immediately on empty string, and short-circuits duplicates',
      () async {
        final bloc = buildBloc();
        bloc.add(const StockSessionsLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final emitted = <StockSessionsState>[];
        final sub = bloc.stream.listen(emitted.add);

        bloc.add(const StockSessionsSearchChanged('a'));
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(emitted, isEmpty);

        bloc.add(const StockSessionsSearchChanged('alpha'));
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(emitted, isEmpty);

        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(emitted.length, 1);
        expect((emitted.last as StockSessionsLoaded).searchQuery, 'alpha');

        bloc.add(const StockSessionsSearchChanged('alpha'));
        await Future<void>.delayed(const Duration(milliseconds: 220));
        expect(emitted.length, 1);

        bloc.add(const StockSessionsSearchChanged(''));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emitted.length, 2);
        expect((emitted.last as StockSessionsLoaded).searchQuery, '');

        await sub.cancel();
        await bloc.close();
      },
    );

    test(
      'manual sync does not double-load via _onSyncStatusUpdated and keeps cached counts accurate',
      () async {
        final bloc = buildBloc();
        bloc.add(const StockSessionsLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        clearInteractions(repo);

        when(() => sync.sync()).thenAnswer((_) async {
          syncStreamCtrl.add(SyncStatus.syncing);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          syncStreamCtrl.add(SyncStatus.idle);
        });

        bloc.add(const StockSessionsSyncRequested());
        await Future<void>.delayed(const Duration(milliseconds: 50));

        verify(() => repo.listSessions()).called(1);

        final loaded = bloc.state as StockSessionsLoaded;
        expect(loaded.activeCount, 1);
        expect(loaded.completedCount, 1);
        expect(loaded.cachedActiveCount, 1);
        expect(loaded.cachedCompletedCount, 1);
        expect(loaded.cachedVisibleSessions, isNotNull);
        expect(loaded.visibleSessions.length, 2);

        await bloc.close();
      },
    );
  });

  group('StockCountDetailBloc regressions', () {
    late _MockRepo repo;

    final session = StockCountSession(
      id: 's1',
      title: 'Main Audit',
      warehouseName: 'WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
      totalItems: 3,
      countedItems: 1,
      matchedItems: 0,
      discrepancyItems: 1,
    );

    final item1 = StockCountItem(
      id: 'i1',
      sessionId: 's1',
      sku: 'SKU-1',
      barcode: '111',
      name: 'Alpha Milk',
      expectedBreakdown: const StockQuantityBreakdown(main: 5),
      expectedQty: 5,
      isCounted: false,
      updatedAt: now,
    );
    final item2 = StockCountItem(
      id: 'i2',
      sessionId: 's1',
      sku: 'SKU-2',
      barcode: '222',
      name: 'Beta Juice',
      expectedBreakdown: const StockQuantityBreakdown(main: 4),
      countedBreakdown: const StockQuantityBreakdown(main: 2),
      expectedQty: 4,
      countedQty: 2,
      isCounted: true,
      updatedAt: now,
    );
    final item3 = StockCountItem(
      id: 'i3',
      sessionId: 's1',
      sku: 'SKU-3',
      barcode: '333',
      name: 'Gamma Tea',
      expectedBreakdown: const StockQuantityBreakdown(main: 3),
      expectedQty: 3,
      isCounted: false,
      updatedAt: now,
    );

    setUp(() {
      repo = _MockRepo();
      when(() => repo.getSession('s1')).thenAnswer((_) async => session);
      when(
        () => repo.listItemsPage(
          sessionId: 's1',
          query: any(named: 'query'),
          filter: any(named: 'filter'),
          positiveExpectedOnly: any(named: 'positiveExpectedOnly'),
          includeTotalCount: any(named: 'includeTotalCount'),
          sort: any(named: 'sort'),
          offset: any(named: 'offset'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => StockItemsPage(
          items: [item1, item2],
          totalMatching: 2,
          hasMore: false,
        ),
      );
    });

    StockCountDetailBloc buildBloc() => StockCountDetailBloc(
      GetStockSessionUseCase(repo),
      ListSessionItemsPageUseCase(repo),
      ListSessionItemsUseCase(repo),
      RecordItemCountUseCase(repo),
      SetItemCountedQtyUseCase(repo),
      ApplyBatchCountsUseCase(repo),
      UpsertStockItemUseCase(repo),
      LinkBarcodeToItemUseCase(repo),
      FinalizeStockSessionUseCase(repo),
    );

    test(
      'StockCountFiltersReset resets query, filter, and sort atomically',
      () async {
        final bloc = buildBloc();
        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountFilterChanged(StockCountFilter.variance));
        bloc.add(const StockCountSortChanged(StockItemsSort.varianceDesc));
        bloc.add(const StockCountSearchChanged('beta'));
        await Future<void>.delayed(const Duration(milliseconds: 220));

        var loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.searchQuery, 'beta');
        expect(loaded.filter, StockCountFilter.variance);
        expect(loaded.sort, StockItemsSort.varianceDesc);

        bloc.add(const StockCountFiltersReset());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.searchQuery, '');
        expect(loaded.filter, StockCountFilter.all);
        expect(loaded.sort, StockItemsSort.nameAsc);
        expect(loaded.effect, isNull);

        await bloc.close();
      },
    );

    test(
      'stale _onNextPageRequested after rapid filter change is discarded and duplicate ids are deduplicated',
      () async {
        final nextPageGate = Completer<StockItemsPage>();

        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item1],
            totalMatching: 2,
            hasMore: true,
          ),
        );
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 1,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer((_) => nextPageGate.future);
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.variance,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item2],
            totalMatching: 1,
            hasMore: false,
          ),
        );

        final bloc = buildBloc();
        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountNextPageRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const StockCountFilterChanged(StockCountFilter.variance));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        nextPageGate.complete(
          StockItemsPage(
            items: [item3],
            totalMatching: 2,
            hasMore: false,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        var loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.filter, StockCountFilter.variance);
        expect(loaded.items.map((e) => e.id), ['i2']);
        expect(loaded.isLoadingMore, isFalse);

        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 1,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item1, item3],
            totalMatching: 2,
            hasMore: false,
          ),
        );

        bloc.add(const StockCountFiltersReset());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const StockCountNextPageRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.items.map((e) => e.id), ['i1', 'i3']);

        await bloc.close();
      },
    );

    test(
      'barcode scan during active search preserves searchQuery for both on-page and off-page scans',
      () async {
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: 'milk',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item1],
            totalMatching: 1,
            hasMore: false,
          ),
        );
        final scannedOnPage = item1.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 1),
          countedQty: 1,
          isCounted: true,
        );
        final scannedOffPage = item3.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 1),
          countedQty: 1,
          isCounted: true,
        );
        when(
          () => repo.recordCountByBarcode(
            sessionId: 's1',
            barcode: '111',
            delta: 1,
            unit: StockCountUnitLevel.main,
          ),
        ).thenAnswer((_) async => scannedOnPage);
        when(
          () => repo.recordCountByBarcode(
            sessionId: 's1',
            barcode: '333',
            delta: 1,
            unit: StockCountUnitLevel.main,
          ),
        ).thenAnswer((_) async => scannedOffPage);

        final bloc = buildBloc();
        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountSearchChanged('milk'));
        await Future<void>.delayed(const Duration(milliseconds: 220));
        expect((bloc.state as StockCountDetailLoaded).searchQuery, 'milk');

        bloc.add(const StockCountBarcodeScanned('111'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        var loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.searchQuery, 'milk');
        expect(loaded.lastScannedItemId, 'i1');

        bloc.add(const StockCountBarcodeScanned('333'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.searchQuery, 'milk');
        expect(loaded.spotlightItem?.id, 'i3');

        await bloc.close();
      },
    );

    test(
      'searchItemsForLinking searches across full session regardless of current page',
      () async {
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: 'Gamma',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: false,
            includeTotalCount: true,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: 50,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item3],
            totalMatching: 1,
            hasMore: false,
          ),
        );

        final bloc = buildBloc();
        expect(await bloc.searchItemsForLinking('Gamma'), isEmpty);

        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final results = await bloc.searchItemsForLinking('Gamma');
        expect(results.map((e) => e.id), ['i3']);

        await bloc.close();
      },
    );

    test(
      'restrictive filter removes item leaving filter, updates totalMatching, and optimistic rollback preserves concurrent searchQuery',
      () async {
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.uncounted,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item1, item3],
            totalMatching: 2,
            hasMore: false,
          ),
        );

        final matchedItem1 = item1.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 5),
          countedQty: 5,
          isCounted: true,
        );
        when(
          () => repo.setItemCountedBreakdown(
            itemId: 'i1',
            mainQty: 5,
            subQty: 0,
            analyticalQty: 0,
            notes: null,
            markUncounted: false,
          ),
        ).thenAnswer((_) async => matchedItem1);

        final failGate = Completer<StockCountItem>();
        when(
          () => repo.setItemCountedBreakdown(
            itemId: 'i3',
            mainQty: 2,
            subQty: 0,
            analyticalQty: 0,
            notes: null,
            markUncounted: false,
          ),
        ).thenAnswer((_) => failGate.future);

        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item1, item2, item3],
            totalMatching: 3,
            hasMore: false,
          ),
        );

        final bloc = buildBloc();
        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountFilterChanged(StockCountFilter.uncounted));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        var loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.totalMatching, 2);

        bloc.add(const StockCountItemMatchedExpected('i1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.items.map((e) => e.id), ['i3']);
        expect(loaded.totalMatching, math.max(0, 1));
        expect(loaded.spotlightItem?.id, 'i1');
        expect(loaded.effect, isA<StockCountUndoAvailableEffect>());

        bloc.add(const StockCountActiveUnitChanged(StockCountUnitLevel.sub));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect((bloc.state as StockCountDetailLoaded).effect, isNull);

        bloc.add(const StockCountFilterChanged(StockCountFilter.all));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: 'Gamma',
            filter: StockItemsFilter.all,
            positiveExpectedOnly: false,
            includeTotalCount: true,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item3],
            totalMatching: 1,
            hasMore: false,
          ),
        );

        bloc.add(const StockCountItemQtyUpdated(itemId: 'i3', mainQty: 2));
        await Future<void>.delayed(Duration.zero);
        expect(
          (bloc.state as StockCountDetailLoaded).pendingItemIds,
          contains('i3'),
        );

        bloc.add(const StockCountSearchChanged('Gamma'));
        await Future<void>.delayed(const Duration(milliseconds: 220));
        expect((bloc.state as StockCountDetailLoaded).searchQuery, 'Gamma');

        failGate.completeError(StateError('write failed'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.searchQuery, 'Gamma');
        expect(loaded.pendingItemIds, isEmpty);
        expect(loaded.session.countedItems, 2);
        expect(loaded.session.matchedItems, 1);
        expect(loaded.session.discrepancyItems, 1);
        final rolledBackI3 = loaded.items.firstWhere((e) => e.id == 'i3');
        expect(rolledBackI3.isCounted, isFalse);
        expect(rolledBackI3.countedBreakdown.main, 0);
        expect(loaded.effect, isA<StockCountDetailErrorEffect>());

        await bloc.close();
      },
    );

    test(
      'overlapping filter and sort changes preserve both criteria via pending query state',
      () async {
        final slowFilterGate = Completer<StockItemsPage>();
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.variance,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer((_) => slowFilterGate.future);
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: '',
            filter: StockItemsFilter.variance,
            positiveExpectedOnly: true,
            includeTotalCount: false,
            sort: StockItemsSort.varianceDesc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item2],
            totalMatching: 1,
            hasMore: false,
          ),
        );

        final bloc = buildBloc();
        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountFilterChanged(StockCountFilter.variance));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const StockCountSortChanged(StockItemsSort.varianceDesc));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        slowFilterGate.complete(
          StockItemsPage(
            items: [item1, item2],
            totalMatching: 2,
            hasMore: false,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.filter, StockCountFilter.variance);
        expect(loaded.sort, StockItemsSort.varianceDesc);
        expect(loaded.items.map((e) => e.id), ['i2']);

        await bloc.close();
      },
    );
  });

  group('StockComparisonCubit regressions', () {
    late _MockRepo repo;

    final sessionA = StockCountSession(
      id: 'sa',
      title: 'A',
      warehouseName: 'WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );
    final sessionB = StockCountSession(
      id: 'sb',
      title: 'B',
      warehouseName: 'WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );

    final itemA1 = StockCountItem(
      id: 'a1',
      sessionId: 'sa',
      sku: 'SKU-1',
      barcode: '111',
      name: 'Milk',
      countedBreakdown: const StockQuantityBreakdown(main: 5),
      isCounted: true,
      updatedAt: now,
    );
    final itemB1 = StockCountItem(
      id: 'b1',
      sessionId: 'sb',
      sku: 'SKU-1',
      barcode: '111',
      name: 'Milk',
      countedBreakdown: const StockQuantityBreakdown(main: 2),
      isCounted: true,
      updatedAt: now,
    );
    final itemA2 = StockCountItem(
      id: 'a2',
      sessionId: 'sa',
      sku: 'SKU-2',
      barcode: '222',
      name: 'Juice',
      countedBreakdown: const StockQuantityBreakdown(main: 3),
      isCounted: true,
      updatedAt: now,
    );
    final itemB2 = StockCountItem(
      id: 'b2',
      sessionId: 'sb',
      sku: 'SKU-2',
      barcode: '222',
      name: 'Juice',
      countedBreakdown: const StockQuantityBreakdown(main: 3),
      isCounted: true,
      updatedAt: now,
    );

    setUp(() {
      repo = _MockRepo();
      when(() => repo.getSession('sa')).thenAnswer((_) async => sessionA);
      when(() => repo.getSession('sb')).thenAnswer((_) async => sessionB);
      when(
        () => repo.listItems('sa'),
      ).thenAnswer((_) async => [itemA1, itemA2]);
      when(
        () => repo.listItems('sb'),
      ).thenAnswer((_) async => [itemB1, itemB2]);
    });

    StockComparisonCubit buildCubit() => StockComparisonCubit(
      CompareStockSessionsUseCase(repo),
      SetItemCountedQtyUseCase(repo),
    );

    test(
      'resetFilters resets query, filter, and sort and is a no-op at defaults',
      () async {
        final cubit = buildCubit();
        await cubit.load('sa', 'sb');

        cubit.setFilter(StockComparisonFilter.conflicts);
        cubit.setSort(StockComparisonSort.nameAsc);
        cubit.setQuery('milk');
        await Future<void>.delayed(const Duration(milliseconds: 220));

        var loaded = cubit.state as StockComparisonLoaded;
        expect(loaded.query, 'milk');
        expect(loaded.filter, StockComparisonFilter.conflicts);
        expect(loaded.sort, StockComparisonSort.nameAsc);
        expect(loaded.filteredRows.length, 1);

        final emitted = <StockComparisonState>[];
        final sub = cubit.stream.listen(emitted.add);

        cubit.resetFilters();
        await Future<void>.delayed(Duration.zero);
        expect(emitted.length, 1);
        loaded = cubit.state as StockComparisonLoaded;
        expect(loaded.query, '');
        expect(loaded.filter, StockComparisonFilter.all);
        expect(loaded.sort, StockComparisonSort.conflictsFirst);
        expect(loaded.filteredRows.length, 2);

        cubit.resetFilters();
        await Future<void>.delayed(Duration.zero);
        expect(emitted.length, 1);

        await sub.cancel();
        await cubit.close();
      },
    );

    test(
      'setQuery debounces non-empty queries, clears immediately on empty string, and short-circuits duplicates',
      () async {
        final cubit = buildCubit();
        await cubit.load('sa', 'sb');

        final emitted = <StockComparisonState>[];
        final sub = cubit.stream.listen(emitted.add);

        cubit.setQuery('m');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(emitted, isEmpty);

        cubit.setQuery('milk');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(emitted, isEmpty);

        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(emitted.length, 1);
        expect((cubit.state as StockComparisonLoaded).query, 'milk');

        cubit.setQuery('milk');
        await Future<void>.delayed(const Duration(milliseconds: 220));
        expect(emitted.length, 1);

        cubit.setQuery('');
        await Future<void>.delayed(Duration.zero);
        expect(emitted.length, 2);
        expect((cubit.state as StockComparisonLoaded).query, '');

        await sub.cancel();
        await cubit.close();
      },
    );

    test(
      'load and resolveConflict safely ignore results when cubit is closed mid-flight',
      () async {
        final sessionGate = Completer<StockCountSession?>();
        when(() => repo.getSession('sa')).thenAnswer((_) => sessionGate.future);
        final cubit1 = buildCubit();
        final loadFuture = cubit1.load('sa', 'sb');
        await cubit1.close();
        sessionGate.complete(sessionA);
        await expectLater(loadFuture, completes);

        when(() => repo.getSession('sa')).thenAnswer((_) async => sessionA);
        final updateGate = Completer<StockCountItem>();
        when(
          () => repo.setItemCountedBreakdown(
            itemId: 'b1',
            mainQty: 5,
            subQty: 0,
            analyticalQty: 0,
            notes: null,
            markUncounted: false,
          ),
        ).thenAnswer((_) => updateGate.future);

        final cubit2 = buildCubit();
        await cubit2.load('sa', 'sb');
        final loaded = cubit2.state as StockComparisonLoaded;
        final conflictRow = loaded.report.rows.firstWhere(
          (r) => r.status == StockComparisonStatus.conflict,
        );
        final resolveFuture = cubit2.resolveConflict(
          row: conflictRow,
          choice: ComparisonResolution.acceptA,
        );
        await cubit2.close();
        updateGate.complete(itemB1);
        await expectLater(resolveFuture, completes);
      },
    );

    test(
      'StockComparisonLoaded value equality works and preserves cached filteredRows when only isResolving or effect change',
      () async {
        final cubit = buildCubit();
        await cubit.load('sa', 'sb');
        final base = cubit.state as StockComparisonLoaded;

        final same = base.copyWith();
        expect(same, equals(base));
        expect(same.hashCode, base.hashCode);
        expect(identical(same.filteredRows, base.filteredRows), isTrue);

        final resolving = base.copyWith(isResolving: true);
        expect(resolving, isNot(equals(base)));
        expect(identical(resolving.filteredRows, base.filteredRows), isTrue);

        final withEffect = resolving.copyWith(
          isResolving: false,
          effect: const StockComparisonResolvedEffect(1),
        );
        expect(identical(withEffect.filteredRows, base.filteredRows), isTrue);

        final filtered = base.copyWith(filter: StockComparisonFilter.matched);
        expect(identical(filtered.filteredRows, base.filteredRows), isFalse);
        expect(filtered.filteredRows.length, 1);

        await cubit.close();
      },
    );
  });

  group('High-speed barcode lookup, incremental KPI & delta queue', () {
    test(
      'StockCountDeltaQueue deduplicates idempotency keys and survives retry',
      () async {
        final queue = StockCountDeltaQueue();
        final now = DateTime(2026, 12, 16);
        final e1 = StockCountDeltaEntry(
          idempotencyKey: 'k1',
          sessionId: 's1',
          itemId: 'i1',
          barcode: '123456',
          deltaUnits: 1,
          unitLevel: StockCountUnitLevel.main,
          scannedAt: now,
        );
        expect(queue.enqueue(e1), isTrue);
        expect(queue.enqueue(e1), isFalse);
        expect(queue.pending.length, 1);

        var attempts = 0;
        await expectLater(
          () => queue.flush((sessionId, batch, key) async {
            attempts++;
            throw Exception('offline');
          }),
          throwsException,
        );
        expect(attempts, 1);
        expect(queue.pending.length, 1);

        final flushed = await queue.flush((sessionId, batch, key) async {
          expect(sessionId, 's1');
          expect(batch.length, 1);
          expect(key, 'k1');
        });
        expect(flushed, 1);
        expect(queue.pending, isEmpty);
      },
    );

    test(
      'StockCountEntityMapper handles zero/negative/overflow and O(1) v2 counters',
      () {
        final now = DateTime.utc(2026, 12, 17);
        final negativeItem = StockCountItemEntity(
          uuid: 'neg-1',
          sessionUuid: 'sess-1',
          sku: 'SKU-01',
          barcode: '٠١٢٣٤٥',
          name: '  صنف سالب ١  ',
          subUnitFactor: 999999, // clamped to maxPackagingFactor (10000)
          analyticalUnitFactor: 1,
          expectedMainQty: -5,
          countedMainQty: 2,
          isCounted: true,
          updatedAt: now,
        );
        StockCountEntityMapper.populateComputedFields(negativeItem);
        expect(
          negativeItem.subUnitFactor,
          StockCountEntityMapper.maxPackagingFactor,
        );
        expect(negativeItem.sessionSkuKey, 'sess-1|sku-01');
        expect(negativeItem.sessionBarcodeKey, 'sess-1|012345');
        expect(negativeItem.nameNormalized, 'صنف سالب 1');
        expect(negativeItem.expectedTotalUnits, -50000);
        expect(negativeItem.varianceKindCode, 2); // surplus (20000 - (-50000))
        expect(negativeItem.absVarianceUnits, 70000);

        final zeroItem = StockCountItemEntity(
          uuid: 'zero-1',
          sessionUuid: 'sess-1',
          sku: 'ZERO',
          barcode: '000',
          name: 'Zero Stock',
          expectedMainQty: 0,
          isCounted: false,
          updatedAt: now,
        );
        StockCountEntityMapper.populateComputedFields(zeroItem);
        expect(zeroItem.expectedTotalUnits, 0);
        expect(zeroItem.varianceKindCode, 0);

        final sessionV2 = StockCountSessionEntity(
          uuid: 'sess-1',
          title: '500K Session',
          warehouseName: 'WH-1',
          createdAt: now,
          updatedAt: now,
          totalItemsCount: 500000,
          countedItemsCount: 120000,
          matchedItemsCount: 100000,
          surplusItemsCount: 15000,
          shortageItemsCount: 5000,
          countersVersion: 2,
        );
        final domain = StockCountEntityMapper.sessionToDomain(sessionV2);
        expect(domain.totalItems, 500000);
        expect(domain.countedItems, 120000);
        expect(domain.matchedItems, 100000);
        expect(domain.surplusItems, 15000);
        expect(domain.shortageItems, 5000);
        expect(domain.discrepancyItems, 20000);
      },
    );

    test(
      'StockCountImportRowMapper preserves signed negative & zero quantities',
      () {
        final def = createStockCountImportDefinition();
        expect(def.maxRows, isNull);
        expect(def.maxFileBytes, isNull);

        final negRow = DocumentRow(
          index: 0,
          cells: {
            'sku': const TextDocumentValue('NEG-1'),
            'barcode': const TextDocumentValue('111222'),
            'name': const TextDocumentValue('Negative Stock'),
            'expected_main_qty': const IntDocumentValue(-30),
            'expected_sub_qty': const IntDocumentValue(-2),
          },
        );
        final negInput = StockCountImportRowMapper.toItemInput(
          negRow,
          sessionId: 's1',
        );
        expect(negInput, isNotNull);
        expect(negInput!.expectedMainQty, -30);
        expect(negInput.expectedSubQty, -2);

        final zeroRow = DocumentRow(
          index: 1,
          cells: {
            'sku': const TextDocumentValue('ZERO-1'),
            'name': const TextDocumentValue('Zero Stock'),
            'expected_main_qty': const IntDocumentValue(0),
          },
        );
        final zeroInput = StockCountImportRowMapper.toItemInput(
          zeroRow,
          sessionId: 's1',
        );
        expect(zeroInput, isNotNull);
        expect(zeroInput!.expectedMainQty, 0);
      },
    );

    test(
      'expandBarcodeLookupCandidates + StockCountRepositoryImpl scan zero & negative expected items via GTIN-14 -> EAN-13',
      () async {
        expect(
          expandBarcodeLookupCandidates('06281006500124'),
          ['06281006500124', '6281006500124'],
        );
        expect(
          expandBarcodeLookupCandidates('00123456789012'),
          ['00123456789012', '0123456789012', '123456789012'],
        );

        final local = _FakeLocalDataSource();
        final repo = StockCountRepositoryImpl(
          local,
          _FakeAtomicWriteCoordinator(),
        );
        final session = await repo.createSession(
          const CreateStockSessionInput(
            title: 'Zero & Neg Scan',
            warehouseName: 'Main',
          ),
        );
        await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'Z-1',
            barcode: '6281006500124',
            name: 'Zero Expected EAN13',
            expectedMainQty: 0,
          ),
        );
        await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'N-1',
            barcode: '9990001112223',
            name: 'Negative Expected',
            expectedMainQty: -5,
          ),
        );

        final scannedZero = await repo.recordCountByBarcode(
          sessionId: session.id,
          barcode: '06281006500124',
          delta: 2,
        );
        expect(scannedZero, isNotNull);
        expect(scannedZero!.countedBreakdown.main, 2);
        expect(scannedZero.varianceKind, StockVarianceKind.surplus);

        final scannedNeg = await repo.recordCountByBarcode(
          sessionId: session.id,
          barcode: '9990001112223',
          delta: 1,
        );
        expect(scannedNeg, isNotNull);
        expect(scannedNeg!.countedBreakdown.main, 1);
        expect(scannedNeg.expectedBreakdown.main, -5);
        expect(scannedNeg.varianceKind, StockVarianceKind.surplus);

        final updatedSession = await repo.getSession(session.id);
        expect(updatedSession!.countedItems, 2);
        expect(updatedSession.surplusItems, 2);
      },
    );

    test(
      'Streaming CompareStockSessionsUseCase & MergeStockSessionsUseCase (>2500 items) preserve positive, zero, and negative expected balances',
      () async {
        final local = _FakeLocalDataSource();
        final repo = StockCountRepositoryImpl(
          local,
          _FakeAtomicWriteCoordinator(),
        );
        final sessionA = await repo.createSession(
          const CreateStockSessionInput(
            title: 'Stream A',
            warehouseName: 'W1',
          ),
        );
        final sessionB = await repo.createSession(
          const CreateStockSessionInput(
            title: 'Stream B',
            warehouseName: 'W1',
          ),
        );

        const total = 2600;
        final inputsA = <StockCountItemInput>[
          for (var i = 0; i < total; i++)
            StockCountItemInput(
              sessionId: sessionA.id,
              sku: 'SKU-$i',
              barcode: 'BAR-$i',
              name: 'Item $i',
              expectedMainQty: i == 0 ? -7 : (i == 1 ? 0 : 10),
              countedMainQty: i < 10 ? 5 : 10,
              isCounted: true,
            ),
        ];
        final inputsB = <StockCountItemInput>[
          for (var i = 0; i < total; i++)
            StockCountItemInput(
              sessionId: sessionB.id,
              sku: 'SKU-$i',
              barcode: 'BAR-$i',
              name: 'Item $i',
              expectedMainQty: i == 0 ? -7 : (i == 1 ? 0 : 10),
              countedMainQty: i == 0 ? 3 : (i < 10 ? 5 : 10),
              isCounted: true,
            ),
        ];
        await repo.importItems(sessionId: sessionA.id, items: inputsA);
        await repo.importItems(sessionId: sessionB.id, items: inputsB);

        final compareUseCase = CompareStockSessionsUseCase(repo);
        final compareRes = await compareUseCase(
          CompareStockSessionsParams(
            sessionIdA: sessionA.id,
            sessionIdB: sessionB.id,
          ),
        );
        expect(compareRes, isA<Ok<StockComparisonReport>>());
        final report = (compareRes as Ok<StockComparisonReport>).value;
        expect(report.rows.length, total);
        expect(report.conflictCount, 1);
        expect(report.exactMatchCount, total - 1);
        final negRow = report.rows.firstWhere((r) => r.sku == 'SKU-0');
        expect(negRow.expectedBreakdown.main, -7);

        final mergeUseCase = MergeStockSessionsUseCase(repo);
        final mergeRes = await mergeUseCase(
          MergeStockSessionsParams(
            sessionIds: [sessionA.id, sessionB.id],
            title: 'Merged Stream',
            warehouseName: 'W1',
          ),
        );
        expect(mergeRes, isA<Ok<StockCountMergeResult>>());
        final merged = (mergeRes as Ok<StockCountMergeResult>).value;
        expect(merged.totalMergedItems, total);
        expect(merged.overlappingItemsCount, total);
        expect(merged.mergedSession.totalItems, total);
        expect(merged.mergedSession.countedItems, total);

        final negPage = await repo.listItemsPage(
          sessionId: merged.mergedSession.id,
          filter: StockItemsFilter.negativeExpected,
        );
        expect(negPage.totalMatching, 1);
        expect(negPage.items.single.expectedBreakdown.main, -7);
        expect(negPage.items.single.countedBreakdown.main, 8);
      },
    );

    test(
      'Blind Count mode hashes supervisor PIN, masks export columns, and blocks matchExpected/variance filters in BLoC',
      () async {
        final pinHash = StockCountSettings.hashSupervisorPin('4321');
        expect(StockCountSettings.verifySupervisorPin('4321', pinHash), isTrue);
        expect(
          StockCountSettings.verifySupervisorPin('0000', pinHash),
          isFalse,
        );

        final local = _FakeLocalDataSource();
        final repo = StockCountRepositoryImpl(
          local,
          _FakeAtomicWriteCoordinator(),
        );
        final session = await repo.createSession(
          CreateStockSessionInput(
            title: 'Blind Session',
            warehouseName: 'WH',
            isBlindCount: true,
            lockPinHash: pinHash,
          ),
        );
        final item = await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'BL-1',
            barcode: '6281009990001',
            name: 'Secret Item',
            expectedMainQty: 50,
          ),
        );

        final bloc = StockCountDetailBloc(
          GetStockSessionUseCase(repo),
          ListSessionItemsPageUseCase(repo),
          ListSessionItemsUseCase(repo),
          RecordItemCountUseCase(repo),
          SetItemCountedQtyUseCase(repo),
          ApplyBatchCountsUseCase(repo),
          UpsertStockItemUseCase(repo),
          LinkBarcodeToItemUseCase(repo),
          FinalizeStockSessionUseCase(repo),
        );
        bloc.add(StockCountDetailLoadRequested(session.id));
        await Future<void>.delayed(const Duration(milliseconds: 30));

        // Attempt variance filter, varianceDesc sort, and matchExpected -> all blocked!
        bloc.add(const StockCountFilterChanged(StockCountFilter.surplus));
        bloc.add(const StockCountSortChanged(StockItemsSort.varianceDesc));
        bloc.add(StockCountItemMatchedExpected(item.id));
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.session.isBlindCount, isTrue);
        expect(loaded.filter, StockCountFilter.all);
        expect(loaded.sort, StockItemsSort.nameAsc);
        expect(loaded.items.single.isCounted, isFalse);

        // Blind report dataset omits expected_* and variance_* columns.
        final reportDataset = StockCountExportHelper.buildDataset(
          session: loaded.session,
          items: loaded.items,
          skuLabel: 'SKU',
          barcodeLabel: 'Barcode',
          nameLabel: 'Name',
          expectedLabel: 'Expected',
          countedLabel: 'Counted',
          varianceLabel: 'Variance',
        );
        final colIds = reportDataset.definition.columns.map((c) => c.id);
        expect(colIds, isNot(contains('expected_main')));
        expect(colIds, isNot(contains('variance_main')));
        expect(colIds, contains('counted_main'));

        // Blind package dataset omits expected & variance columns too.
        final pkgDataset = StockCountExportHelper.buildBlindPackageDataset(
          session: loaded.session,
          items: loaded.items,
        );
        final pkgIds = pkgDataset.definition.columns.map((c) => c.id);
        expect(pkgIds, isNot(contains('expected_main')));
        expect(pkgIds, containsAll(['sku', 'barcode', 'name']));

        await bloc.close();
      },
    );

    test(
      'blind package import allows omitted expected_main_qty and shows items with expected=0',
      () async {
        final def = createStockCountDocumentDefinition();
        final expectedMainCol = def.columns.firstWhere(
          (c) => c.id == 'expected_main_qty',
        );
        expect(expectedMainCol.isRequired, isFalse);

        final session = StockCountSession(
          id: 's-blind-pkg',
          title: 'Blind Package Session',
          warehouseName: 'WH-B',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 1,
          zeroExpectedItems: 1,
          isBlindCount: true,
        );
        expect(session.positiveExpectedItems, 0);
        expect(session.visibleTotalItems, 1);

        final item = StockCountItem(
          id: 'item-bp-1',
          sessionId: session.id,
          sku: 'BP-1',
          barcode: '9990001',
          name: 'Blind Package Item',
          unit: 'Box',
          subUnitFactor: 1,
          analyticalUnitFactor: 1,
          isCounted: false,
          updatedAt: now,
        );

        final repo = _MockRepo();
        when(
          () => repo.getSession(session.id),
        ).thenAnswer((_) async => session);
        when(
          () => repo.listItemsPage(
            sessionId: session.id,
            query: any(named: 'query'),
            searchScope: StockSearchScope.all,
            filter: any(named: 'filter'),
            positiveExpectedOnly: false,
            includeTotalCount: any(named: 'includeTotalCount'),
            sort: any(named: 'sort'),
            offset: any(named: 'offset'),
            limit: any(named: 'limit'),
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [item],
            hasMore: false,
            totalMatching: 1,
          ),
        );

        final bloc = StockCountDetailBloc(
          GetStockSessionUseCase(repo),
          ListSessionItemsPageUseCase(repo),
          ListSessionItemsUseCase(repo),
          RecordItemCountUseCase(repo),
          SetItemCountedQtyUseCase(repo),
          ApplyBatchCountsUseCase(repo),
          UpsertStockItemUseCase(repo),
          LinkBarcodeToItemUseCase(repo),
          FinalizeStockSessionUseCase(repo),
        );
        bloc.add(StockCountDetailLoadRequested(session.id));
        await Future<void>.delayed(const Duration(milliseconds: 30));

        final loaded = bloc.state as StockCountDetailLoaded;
        expect(loaded.items, hasLength(1));
        expect(loaded.totalMatching, 1);

        verify(
          () => repo.listItemsPage(
            sessionId: session.id,
            query: '',
            searchScope: StockSearchScope.all,
            filter: StockItemsFilter.all,
            positiveExpectedOnly: false,
            includeTotalCount: false,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: StockCountDetailBloc.pageSize,
          ),
        ).called(1);

        await bloc.close();
      },
    );

    test(
      'CompareStockSessionsUseCase rejects blind sessions and MergeStockSessionsUseCase preserves isBlindCount',
      () async {
        final blindA = StockCountSession(
          id: 'blind-a',
          title: 'Blind A',
          warehouseName: 'WH',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          isBlindCount: true,
          lockPinHash: 'hash-123',
        );
        final blindB = StockCountSession(
          id: 'blind-b',
          title: 'Blind B',
          warehouseName: 'WH',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          isBlindCount: true,
        );

        final repo = _MockRepo();
        when(() => repo.getSession('blind-a')).thenAnswer((_) async => blindA);
        when(() => repo.getSession('blind-b')).thenAnswer((_) async => blindB);
        when(() => repo.listItems(any())).thenAnswer((_) async => const []);
        when(() => repo.createSession(any())).thenAnswer(
          (inv) async {
            final input =
                inv.positionalArguments.first as CreateStockSessionInput;
            return StockCountSession(
              id: 'merged-1',
              title: input.title,
              warehouseName: input.warehouseName,
              status: StockCountStatus.inProgress,
              createdAt: now,
              updatedAt: now,
              isBlindCount: input.isBlindCount,
              lockPinHash: input.lockPinHash,
            );
          },
        );
        when(() => repo.getSession('merged-1')).thenAnswer(
          (_) async => StockCountSession(
            id: 'merged-1',
            title: 'Merged',
            warehouseName: 'WH',
            status: StockCountStatus.inProgress,
            createdAt: now,
            updatedAt: now,
            isBlindCount: true,
            lockPinHash: 'hash-123',
          ),
        );

        final compareUseCase = CompareStockSessionsUseCase(repo);
        final compareRes = await compareUseCase(
          const CompareStockSessionsParams(
            sessionIdA: 'blind-a',
            sessionIdB: 'blind-b',
          ),
        );
        expect(compareRes, isA<Err<StockComparisonReport>>());

        final mergeUseCase = MergeStockSessionsUseCase(repo);
        final mergeRes = await mergeUseCase(
          const MergeStockSessionsParams(
            sessionIds: ['blind-a', 'blind-b'],
            title: 'Merged',
            warehouseName: 'WH',
          ),
        );
        expect(mergeRes, isA<Ok<StockCountMergeResult>>());
        final merged =
            (mergeRes as Ok<StockCountMergeResult>).value.mergedSession;
        expect(merged.isBlindCount, isTrue);
        expect(merged.lockPinHash, 'hash-123');
      },
    );

    test(
      'StockCountStreamingPersistenceAdapter auto-detects blind package without expected columns and activates blind mode on session',
      () async {
        final local = _FakeLocalDataSource();
        final repo = StockCountRepositoryImpl(
          local,
          _FakeAtomicWriteCoordinator(),
        );
        final session = await repo.createSession(
          const CreateStockSessionInput(
            title: 'Auto Blind Session',
            warehouseName: 'WH',
            isBlindCount: false,
          ),
        );
        expect(session.isBlindCount, isFalse);

        final adapter = StockCountStreamingPersistenceAdapter(
          repository: repo,
          sessionId: session.id,
          duplicatePolicy: DuplicatePolicy.skip,
        );
        await adapter.beginTransaction();
        await adapter.saveChunk([
          DocumentRow(
            index: 0,
            cells: const {
              'sku': TextDocumentValue('BLIND-1'),
              'barcode': TextDocumentValue('628000111'),
              'name': TextDocumentValue('Blind Auto Item'),
              'unit': TextDocumentValue('pcs'),
              'expected_main_qty': NullDocumentValue(ColumnType.integer),
              'expected_sub_qty': NullDocumentValue(ColumnType.integer),
              'expected_analytical_qty': NullDocumentValue(ColumnType.integer),
              'sub_unit_factor': IntDocumentValue(1),
              'analytical_unit_factor': IntDocumentValue(1),
            },
          ),
        ]);
        await adapter.commitTransaction();

        final updatedSession = await repo.getSession(session.id);
        expect(updatedSession?.isBlindCount, isTrue);
        expect(updatedSession?.totalItems, 1);
      },
    );
  });
}
