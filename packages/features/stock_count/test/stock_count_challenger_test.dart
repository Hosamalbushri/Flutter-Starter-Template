import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:architecture/architecture.dart';
import 'package:database/database.dart';
import 'package:feature_stock_count/feature_stock_count.dart';
import 'package:feature_stock_count/src/data/local/stock_count_entity_mapper.dart';
import 'package:feature_stock_count/src/data/local/stock_count_local_data_source.dart';
import 'package:feature_stock_count/src/data/repositories/stock_count_repository_impl.dart';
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
import 'package:feature_stock_count/src/locator.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_comparison/stock_comparison_cubit.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_event.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_state.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_bloc.dart';
import 'package:feature_stock_count/src/presentation/screens/quick_stock_count_screen.dart';
import 'package:feature_stock_count/src/presentation/screens/stock_comparison_screen.dart';
import 'package:feature_stock_count/src/presentation/screens/stock_count_session_screen.dart';
import 'package:feature_stock_count/src/presentation/screens/stock_sessions_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rev_sync/rev_sync.dart';

class _MockRepo extends Mock implements StockCountRepository {}

class _MockSyncController extends Mock implements StockCountSyncController {}

class _FakeAtomic implements AtomicWriteCoordinator {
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

StockCountItemEntity _cloneItem(StockCountItemEntity e) {
  return StockCountItemEntity(
    id: e.id,
    uuid: e.uuid,
    sessionUuid: e.sessionUuid,
    sku: e.sku,
    barcode: e.barcode,
    name: e.name,
    unit: e.unit,
    subUnitFactor: e.subUnitFactor,
    analyticalUnitFactor: e.analyticalUnitFactor,
    expectedMainQty: e.expectedMainQty,
    expectedSubQty: e.expectedSubQty,
    expectedAnalyticalQty: e.expectedAnalyticalQty,
    countedMainQty: e.countedMainQty,
    countedSubQty: e.countedSubQty,
    countedAnalyticalQty: e.countedAnalyticalQty,
    expectedQty: e.expectedQty,
    countedQty: e.countedQty,
    isCounted: e.isCounted,
    notes: e.notes,
    updatedAt: e.updatedAt,
  );
}

class _ControllableLocalDataSource implements StockCountLocalDataSource {
  final Map<String, StockCountSessionEntity> sessions = {};
  final Map<String, StockCountItemEntity> items = {};
  int nextId = 1;

  Completer<void>? listItemsMatchingGate;

  @override
  Future<List<StockCountSessionEntity>> listVisibleSessions() async {
    return sessions.values
        .where((s) => s.syncState != SyncState.pendingDelete)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<StockCountSessionEntity?> getByUuid(String uuid) async =>
      sessions[uuid];

  @override
  Future<StockCountSessionEntity> putNewSession(
    StockCountSessionEntity entity,
  ) async {
    if (entity.id == 0) entity.id = nextId++;
    entity.syncState = SyncState.pendingCreate;
    sessions[entity.uuid] = entity;
    return entity;
  }

  @override
  Future<void> put(StockCountSessionEntity row) async {
    if (row.id == 0) row.id = nextId++;
    sessions[row.uuid] = row;
  }

  @override
  Future<void> hardDelete(StockCountSessionEntity row) async {
    sessions.remove(row.uuid);
    await deleteItemsForSession(row.uuid);
  }

  @override
  Future<void> markSessionDeleted(String sessionUuid) async {
    final existing = sessions[sessionUuid];
    if (existing == null) return;
    if (existing.syncState == SyncState.pendingCreate) {
      sessions.remove(sessionUuid);
      await deleteItemsForSession(sessionUuid);
      return;
    }
    existing
      ..syncState = SyncState.pendingDelete
      ..updatedAt = DateTime.now().toUtc();
  }

  @override
  Future<List<StockCountSessionEntity>> listPending() async => sessions.values
      .where((s) => s.syncState != SyncState.synced)
      .toList(growable: false);

  @override
  Future<List<StockCountItemEntity>> listItemsForSession(
    String sessionUuid,
  ) async {
    return items.values
        .where((i) => i.sessionUuid == sessionUuid)
        .map(_cloneItem)
        .toList()
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
  }

  @override
  Future<List<StockCountItemEntity>> listItemsForSessions(
    List<String> sessionUuids,
  ) async {
    final set = sessionUuids.toSet();
    return items.values
        .where((i) => set.contains(i.sessionUuid))
        .map(_cloneItem)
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
    final filtered = items.values
        .where((i) {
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
        })
        .map(_cloneItem)
        .toList();

    switch (sort) {
      case StockItemsSort.nameAsc:
        filtered.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case StockItemsSort.varianceDesc:
        filtered.sort((a, b) {
          final cmp = b.absVarianceUnits.compareTo(a.absVarianceUnits);
          return cmp != 0
              ? cmp
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      case StockItemsSort.updatedDesc:
        filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case StockItemsSort.uncountedFirst:
        filtered.sort((a, b) {
          final cmp = (a.isCounted ? 1 : 0).compareTo(b.isCounted ? 1 : 0);
          return cmp != 0
              ? cmp
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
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
    final snapshot = _queryMatching(
      sessionUuid: sessionUuid,
      query: query,
      filter: filter,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
    if (listItemsMatchingGate != null) {
      await listItemsMatchingGate!.future;
    }
    return snapshot;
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
    final all = _queryMatching(
      sessionUuid: sessionUuid,
      query: query,
      filter: filter,
      positiveExpectedOnly: positiveExpectedOnly,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
    if (listItemsMatchingGate != null) {
      await listItemsMatchingGate!.future;
    }
    return (
      items: all.skip(offset).take(limit).toList(growable: false),
      totalCount: all.length,
    );
  }

  @override
  Future<StockCountItemEntity?> findFirstUncountedItem(
    String sessionUuid,
  ) async {
    final uncounted =
        items.values
            .where((i) => i.sessionUuid == sessionUuid && !i.isCounted)
            .map(_cloneItem)
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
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
    return items.values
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
        .map(_cloneItem)
        .toList(growable: false);
  }

  @override
  Future<StockCountItemEntity?> getItemByUuid(String itemUuid) async {
    final found = items[itemUuid];
    return found == null ? null : _cloneItem(found);
  }

  @override
  Future<StockCountItemEntity?> findItemByBarcode(
    String sessionUuid,
    String barcode,
  ) async {
    final target = barcode.toLowerCase();
    for (final item in items.values) {
      if (item.sessionUuid == sessionUuid &&
          item.barcode.toLowerCase() == target) {
        return _cloneItem(item);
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
    for (final item in items.values) {
      if (item.sessionUuid == sessionUuid && item.sku.toLowerCase() == target) {
        return _cloneItem(item);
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
    if (entity.id == 0) entity.id = nextId++;
    items[entity.uuid] = _cloneItem(entity);
    return entity;
  }

  @override
  Future<void> putItems(List<StockCountItemEntity> entities) async {
    for (final entity in entities) {
      if (entity.id == 0) entity.id = nextId++;
      items[entity.uuid] = _cloneItem(entity);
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
    items.removeWhere((_, v) => v.sessionUuid == sessionUuid);
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(StockItemsFilter.all);
    registerFallbackValue(StockItemsSort.nameAsc);
    registerFallbackValue(StockCountUnitLevel.main);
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

  group('Probe 1: 3-tier UOM & Variance Differential', () {
    test(
      'sessionToDomain, listItemsPage(matched/variance), and StockCountItem domain math agree on boundary cases',
      () async {
        final local = _ControllableLocalDataSource();
        final repo = StockCountRepositoryImpl(local, _FakeAtomic());
        final now = DateTime.utc(2026, 4, 1);
        final sessionEntity = StockCountSessionEntity(
          uuid: 's-uom',
          title: 'UOM Probe',
          warehouseName: 'WH',
          statusCode: StockCountStatus.inProgress.code,
          createdAt: now,
          updatedAt: now,
        );
        await local.putNewSession(sessionEntity);

        final testEntities = <StockCountItemEntity>[
          StockCountItemEntity(
            uuid: 'u-zero',
            sessionUuid: 's-uom',
            sku: 'Z-0',
            barcode: 'B-0',
            name: 'Zero',
            subUnitFactor: 1,
            analyticalUnitFactor: 1,
            expectedMainQty: 0,
            countedMainQty: 0,
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItemEntity(
            uuid: 'u-carry',
            sessionUuid: 's-uom',
            sku: 'C-1',
            barcode: 'B-1',
            name: 'CarryBoundary',
            subUnitFactor: 24,
            analyticalUnitFactor: 12,
            expectedMainQty: 1,
            countedMainQty: 0,
            countedSubQty: 23,
            countedAnalyticalQty: 12,
            expectedQty: 1.0,
            countedQty: 1.0,
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItemEntity(
            uuid: 'u-tiny',
            sessionUuid: 's-uom',
            sku: 'T-1',
            barcode: 'B-2',
            name: 'TinyDiff',
            subUnitFactor: 100000,
            analyticalUnitFactor: 100000,
            expectedMainQty: 5,
            countedMainQty: 5,
            countedAnalyticalQty: 1,
            expectedQty: 5.0,
            countedQty: 5.0000000001,
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItemEntity(
            uuid: 'u-badfactor',
            sessionUuid: 's-uom',
            sku: 'BF-1',
            barcode: 'B-3',
            name: 'BadFactor',
            subUnitFactor: 0,
            analyticalUnitFactor: -3,
            expectedMainQty: 2,
            expectedSubQty: 1,
            countedMainQty: 3,
            expectedQty: 3.0,
            countedQty: 3.0,
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItemEntity(
            uuid: 'u-neg',
            sessionUuid: 's-uom',
            sku: 'N-1',
            barcode: 'B-4',
            name: 'Neg',
            subUnitFactor: 10,
            analyticalUnitFactor: 1,
            expectedMainQty: 0,
            countedMainQty: -1,
            countedSubQty: 5,
            isCounted: true,
            updatedAt: now,
          ),
        ];

        await local.putItems(testEntities);

        final sessionDomain = StockCountEntityMapper.sessionToDomain(
          sessionEntity,
          items: testEntities,
        );
        final domainItems = testEntities
            .map(StockCountEntityMapper.itemToDomain)
            .toList();

        final expectedMatched = domainItems
            .where((i) => i.varianceKind == StockVarianceKind.matched)
            .map((i) => i.id)
            .toSet();
        final expectedVariance = domainItems
            .where(
              (i) =>
                  i.varianceKind == StockVarianceKind.surplus ||
                  i.varianceKind == StockVarianceKind.shortage,
            )
            .map((i) => i.id)
            .toSet();

        expect(sessionDomain.matchedItems, expectedMatched.length);
        expect(sessionDomain.discrepancyItems, expectedVariance.length);

        final matchedPage = await repo.listItemsPage(
          sessionId: 's-uom',
          filter: StockItemsFilter.matched,
        );
        final variancePage = await repo.listItemsPage(
          sessionId: 's-uom',
          filter: StockItemsFilter.variance,
          sort: StockItemsSort.varianceDesc,
        );

        expect(
          matchedPage.items.map((e) => e.id).toSet(),
          expectedMatched,
        );
        expect(
          variancePage.items.map((e) => e.id).toSet(),
          expectedVariance,
        );
      },
    );

    test(
      'upsertItem with maxQty (1<<30) and maxFactor (100000) does not overflow 64-bit int variance',
      () async {
        final local = _ControllableLocalDataSource();
        final repo = StockCountRepositoryImpl(local, _FakeAtomic());
        final session = await repo.createSession(
          const CreateStockSessionInput(title: 'Max', warehouseName: 'WH'),
        );

        final item = await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'MAX-1',
            barcode: 'MAX-1',
            name: 'Max Item',
            subUnitFactor: 100000,
            analyticalUnitFactor: 100000,
            expectedMainQty: 1 << 30,
            countedMainQty: (1 << 30) - 1,
            isCounted: true,
          ),
        );

        expect(item.varianceTotalUnits, isNegative);
        expect(item.varianceKind, StockVarianceKind.shortage);
      },
    );

    test(
      'varianceDesc tie-breaking matches nameAsc case-insensitive ordering',
      () async {
        final local = _ControllableLocalDataSource();
        final repo = StockCountRepositoryImpl(local, _FakeAtomic());
        final now = DateTime.utc(2026, 4, 1);
        final sessionEntity = StockCountSessionEntity(
          uuid: 's-tie',
          title: 'Tie',
          warehouseName: 'WH',
          statusCode: StockCountStatus.inProgress.code,
          createdAt: now,
          updatedAt: now,
        );
        await local.putNewSession(sessionEntity);
        await local.putItems([
          StockCountItemEntity(
            uuid: '1',
            sessionUuid: 's-tie',
            sku: 'S1',
            barcode: 'B1',
            name: 'Banana',
            expectedMainQty: 5,
            countedMainQty: 3,
            isCounted: true,
            updatedAt: now,
          ),
          StockCountItemEntity(
            uuid: '2',
            sessionUuid: 's-tie',
            sku: 'S2',
            barcode: 'B2',
            name: 'apple',
            expectedMainQty: 5,
            countedMainQty: 7,
            isCounted: true,
            updatedAt: now,
          ),
        ]);

        final nameAsc = await repo.listItemsPage(
          sessionId: 's-tie',
          sort: StockItemsSort.nameAsc,
        );
        final varDesc = await repo.listItemsPage(
          sessionId: 's-tie',
          sort: StockItemsSort.varianceDesc,
        );

        expect(
          varDesc.items.map((e) => e.name).toList(),
          nameAsc.items.map((e) => e.name).toList(),
        );
      },
    );
  });

  group('Probe 2: Cache Stale-Read & Concurrency', () {
    test(
      'interleaving listItemsPage with mutations invalidates cache properly',
      () async {
        final local = _ControllableLocalDataSource();
        final repo = StockCountRepositoryImpl(local, _FakeAtomic());
        final session = await repo.createSession(
          const CreateStockSessionInput(title: 'Cache', warehouseName: 'WH'),
        );

        await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'SKU-1',
            barcode: '111',
            name: 'Item 1',
            expectedMainQty: 5,
            countedMainQty: 3,
            isCounted: true,
          ),
        );

        var page = await repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );
        expect(page.totalMatching, 1);

        await repo.recordCountByBarcode(
          sessionId: session.id,
          barcode: '111',
          delta: 2,
        );
        page = await repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );
        expect(page.totalMatching, 0);

        final all = await repo.listItems(session.id);
        await repo.setItemCountedBreakdown(
          itemId: all.first.id,
          mainQty: 1,
          subQty: 0,
          analyticalQty: 0,
        );
        page = await repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );
        expect(page.totalMatching, 1);

        await repo.linkBarcodeToItem(itemId: all.first.id, barcode: '999');
        await repo.applyBatchCounts(
          sessionId: session.id,
          barcodeDeltas: const {'999': 4},
        );
        page = await repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );
        expect(page.totalMatching, 0);

        await repo.importItems(
          sessionId: session.id,
          items: [
            StockCountItemInput(
              sessionId: session.id,
              sku: 'SKU-1',
              barcode: '999',
              name: 'Item 1',
              expectedMainQty: 10,
            ),
          ],
        );
        page = await repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );
        expect(page.totalMatching, 1);
      },
    );

    test(
      'in-flight listItemsPage cache miss completing after concurrent mutation does not poison _queryCache with stale results',
      () async {
        final local = _ControllableLocalDataSource();
        final repo = StockCountRepositoryImpl(local, _FakeAtomic());
        final session = await repo.createSession(
          const CreateStockSessionInput(title: 'Race', warehouseName: 'WH'),
        );
        await repo.upsertItem(
          StockCountItemInput(
            sessionId: session.id,
            sku: 'SKU-1',
            barcode: '111',
            name: 'Item 1',
            expectedMainQty: 5,
            countedMainQty: 3,
            isCounted: true,
          ),
        );

        final gate = Completer<void>();
        local.listItemsMatchingGate = gate;

        final inFlightRead = repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );

        await Future<void>.delayed(Duration.zero);

        await repo.recordCountByBarcode(
          sessionId: session.id,
          barcode: '111',
          delta: 2,
        );

        local.listItemsMatchingGate = null;
        gate.complete();
        await inFlightRead;

        final afterMutation = await repo.listItemsPage(
          sessionId: session.id,
          filter: StockItemsFilter.variance,
        );
        expect(afterMutation.totalMatching, 0);
      },
    );

    test(
      'StockCountDetailBloc: search + concurrent filter change preserves searchQuery and uses latest criteria',
      () async {
        final repo = _MockRepo();
        final now = DateTime.utc(2026);
        final session = StockCountSession(
          id: 's1',
          title: 'Audit',
          warehouseName: 'WH',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 1,
        );
        final item = StockCountItem(
          id: 'i1',
          sessionId: 's1',
          sku: 'SKU-1',
          barcode: '111',
          name: 'Milk',
          expectedBreakdown: const StockQuantityBreakdown(main: 5),
          countedBreakdown: const StockQuantityBreakdown(main: 3),
          isCounted: true,
          updatedAt: now,
        );

        when(() => repo.getSession('s1')).thenAnswer((_) async => session);
        final searchGate = Completer<StockItemsPage>();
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
        ).thenAnswer((inv) async {
          final q = inv.namedArguments[#query] as String;
          if (q == 'milk') {
            return searchGate.future;
          }
          return StockItemsPage(
            items: [item],
            totalMatching: 1,
            hasMore: false,
          );
        });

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
        addTearDown(bloc.close);

        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountSearchChanged('milk'));
        await Future<void>.delayed(const Duration(milliseconds: 200));

        bloc.add(const StockCountFilterChanged(StockCountFilter.variance));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        searchGate.complete(
          StockItemsPage(items: [item], totalMatching: 1, hasMore: false),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final state = bloc.state as StockCountDetailLoaded;
        expect(state.filter, StockCountFilter.variance);
        expect(state.searchQuery, 'milk');
      },
    );

    test(
      'StockCountDetailBloc: failed optimistic rollback under uncounted filter + concurrent filter change does not corrupt session.countedItems',
      () async {
        final repo = _MockRepo();
        final now = DateTime.utc(2026);
        final session = StockCountSession(
          id: 's1',
          title: 'Audit',
          warehouseName: 'WH',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 1,
          countedItems: 0,
        );
        final uncounted = StockCountItem(
          id: 'i1',
          sessionId: 's1',
          sku: 'SKU-1',
          barcode: '111',
          name: 'Milk',
          expectedBreakdown: const StockQuantityBreakdown(main: 5),
          isCounted: false,
          updatedAt: now,
        );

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
            items: [uncounted],
            totalMatching: 1,
            hasMore: false,
          ),
        );

        final writeGate = Completer<StockCountItem>();
        when(
          () => repo.setItemCountedBreakdown(
            itemId: 'i1',
            mainQty: 1,
            subQty: 0,
            analyticalQty: 0,
            notes: any(named: 'notes'),
            markUncounted: false,
          ),
        ).thenAnswer((_) => writeGate.future);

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
        addTearDown(bloc.close);

        bloc.add(const StockCountDetailLoadRequested('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const StockCountFilterChanged(StockCountFilter.uncounted));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountItemQtyUpdated(itemId: 'i1', mainQty: 1));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        bloc.add(const StockCountFilterChanged(StockCountFilter.all));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        writeGate.completeError(StateError('DB write failed'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final state = bloc.state as StockCountDetailLoaded;
        expect(state.pendingItemIds, isEmpty);
        expect(state.items.single.isCounted, isFalse);
        expect(state.session.countedItems, 0);
      },
    );
  });

  group('Probe 3: Widget Boundary / Overflow / RTL / Touch Targets', () {
    Future<List<String>> pumpWithErrorCapture(
      WidgetTester tester, {
      required Widget child,
      required Size size,
      required Locale locale,
      double textScale = 1.35,
      Future<void> Function()? afterPump,
    }) async {
      final errors = <String>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details.toString());
      };
      try {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.light(),
            builder: (context, widget) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: size,
                textScaler: TextScaler.linear(textScale),
              ),
              child: widget!,
            ),
            home: child,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        if (afterPump != null) {
          await afterPump();
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 400));
      } finally {
        FlutterError.onError = oldHandler;
        tester.view.reset();
      }
      return errors;
    }

    final viewports = <Size>[
      const Size(320, 568),
      const Size(600, 800),
      const Size(900, 800),
    ];
    final locales = <Locale>[const Locale('ar'), const Locale('en')];

    for (final size in viewports) {
      for (final locale in locales) {
        testWidgets(
          'AppSearchFilterBar zero overflow & >=44dp touch targets at ${size.width.toInt()}x${size.height.toInt()} (${locale.languageCode})',
          (tester) async {
            final ctrl = TextEditingController(text: 'مياه معدنية فاخرة جداً');
            addTearDown(ctrl.dispose);

            final errors = await pumpWithErrorCapture(
              tester,
              size: size,
              locale: locale,
              child: Scaffold(
                body: AppSearchFilterBar<StockCountFilter, StockItemsSort>(
                  searchController: ctrl,
                  searchHint:
                      'ابحث بالاسم أو رمز الصنف أو الباركود الطويل جداً...',
                  onSearchChanged: (_) {},
                  onSearchClear: ctrl.clear,
                  trailingAction: IconButton(
                    onPressed: () {},
                    icon: const FaIcon(FontAwesomeIcons.barcode),
                  ),
                  filters: const [
                    AppFilterItem(
                      value: StockCountFilter.all,
                      label: 'جميع الأصناف المسجلة',
                      count: 1200,
                    ),
                    AppFilterItem(
                      value: StockCountFilter.variance,
                      label: 'أصناف بها فروقات كبيرة',
                      count: 45,
                    ),
                  ],
                  selectedFilter: StockCountFilter.variance,
                  defaultFilter: StockCountFilter.all,
                  onFilterChanged: (_) {},
                  sortOptions: const [
                    AppSortOption(
                      value: StockItemsSort.nameAsc,
                      label: 'الاسم تصاعدياً',
                      icon: FontAwesomeIcons.arrowDownAZ,
                    ),
                    AppSortOption(
                      value: StockItemsSort.varianceDesc,
                      label: 'الأكبر فارقاً في الكميات المخزنية',
                      shortLabel: 'أكبر فارق مخزني',
                      icon: FontAwesomeIcons.triangleExclamation,
                    ),
                  ],
                  selectedSort: StockItemsSort.varianceDesc,
                  defaultSort: StockItemsSort.nameAsc,
                  onSortChanged: (_) {},
                  resultsCountText: '45 نتيجة مطابقة',
                  resetLabel: 'إعادة ضبط الفلاتر',
                ),
              ),
              afterPump: () async {
                final sortBox = tester.getSize(
                  find.byType(AppSortButton<StockItemsSort>),
                );
                expect(sortBox.width, greaterThanOrEqualTo(44));
                expect(sortBox.height, greaterThanOrEqualTo(44));
              },
            );

            expect(
              errors,
              isEmpty,
              reason: 'Unexpected FlutterErrors on AppSearchFilterBar',
            );
          },
        );
      }
    }

    testWidgets(
      'StockSessionsListScreen zero overflow at 320x568 / 600x800 / 900x800 AR+EN',
      (tester) async {
        final repo = _MockRepo();
        final sync = _MockSyncController();
        final syncStream = StreamController<SyncStatus>.broadcast();
        addTearDown(syncStream.close);
        when(() => sync.statusStream).thenAnswer((_) => syncStream.stream);
        when(() => sync.statusNow).thenReturn(SyncStatus.idle);

        final now = DateTime.utc(2026, 4, 1);
        final longSessions = [
          StockCountSession(
            id: 's1',
            title:
                'جرد المستودع الرئيسي للمنطقة الوسطى والمستلزمات الطبية الربع الرابع',
            warehouseName: 'مستودع الرياض المركزي رقم ١ - القسم الشمالي',
            status: StockCountStatus.inProgress,
            createdAt: now,
            updatedAt: now,
            totalItems: 120,
            countedItems: 45,
            discrepancyItems: 8,
          ),
          StockCountSession(
            id: 's2',
            title: 'جرد نهاية العام للمنتجات الغذائية والمشروبات المبردة',
            warehouseName: 'مستودع جدة الإقليمي',
            status: StockCountStatus.completed,
            createdAt: now,
            updatedAt: now,
            totalItems: 60,
            countedItems: 60,
            matchedItems: 60,
          ),
        ];
        when(() => repo.listSessions()).thenAnswer((_) async => longSessions);

        await getIt.reset();
        addTearDown(getIt.reset);
        getIt.registerFactory<StockSessionsBloc>(
          () => StockSessionsBloc(
            ListStockSessionsUseCase(repo),
            CreateStockSessionUseCase(repo),
            DeleteStockSessionUseCase(repo),
            MergeStockSessionsUseCase(repo),
            sync,
          ),
        );

        for (final size in viewports) {
          for (final locale in locales) {
            final errors = await pumpWithErrorCapture(
              tester,
              size: size,
              locale: locale,
              child: const StockSessionsListScreen(),
              afterPump: () async {
                await tester.pump(const Duration(milliseconds: 300));
              },
            );
            expect(
              errors,
              isEmpty,
              reason: 'Overflow on StockSessionsListScreen $size $locale',
            );
          }
        }
      },
    );

    testWidgets(
      'StockCountSessionScreen zero overflow at 320x568 / 600x800 / 900x800 AR+EN including isFinalizing',
      (tester) async {
        final repo = _MockRepo();
        final now = DateTime.utc(2026, 4, 1);
        final session = StockCountSession(
          id: 's1',
          title: 'جلسة الجرد الشاملة للمستودع المركزي رقم واحد',
          warehouseName: 'مستودع الرياض الرئيسي - بوابة الشحن الشرقية',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 2,
          countedItems: 1,
          discrepancyItems: 1,
        );
        final item = StockCountItem(
          id: 'i1',
          sessionId: 's1',
          sku: 'SKU-LONG-99887766',
          barcode: '62810000012345',
          name: 'مياه شرب معبأة طبيعية قليلة الصوديوم ٣٣٠ مل كرتون',
          subUnitFactor: 24,
          analyticalUnitFactor: 12,
          expectedBreakdown: const StockQuantityBreakdown(
            main: 12,
            sub: 5,
            analytical: 6,
          ),
          countedBreakdown: const StockQuantityBreakdown(
            main: 10,
            sub: 2,
            analytical: 1,
          ),
          isCounted: true,
          updatedAt: now,
        );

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
            items: [item],
            totalMatching: 1,
            hasMore: false,
          ),
        );

        final finalizeCompleter = Completer<StockCountSession>();
        when(
          () => repo.finalizeSession('s1'),
        ).thenAnswer((_) => finalizeCompleter.future);

        final allFailures = <String>[];
        for (final size in viewports) {
          for (final locale in locales) {
            await getIt.reset();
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
            getIt.registerFactory<StockCountDetailBloc>(() => bloc);

            final errors = await pumpWithErrorCapture(
              tester,
              size: size,
              locale: locale,
              child: const StockCountSessionScreen(sessionId: 's1'),
              afterPump: () async {
                await tester.pump(const Duration(milliseconds: 200));
                bloc.add(const StockCountSessionFinalized());
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 50));
              },
            );
            unawaited(bloc.close());
            if (errors.isNotEmpty) {
              allFailures.add(
                '$size ${locale.languageCode}: ${errors.length} error(s)\n${errors.join('\n')}',
              );
            }
          }
        }
        await getIt.reset();
        expect(allFailures, isEmpty);
      },
    );

    testWidgets(
      'QuickStockCountScreen zero overflow at 320x568 / 600x800 / 900x800 AR+EN with spotlightItem and active filter',
      (tester) async {
        final repo = _MockRepo();
        final now = DateTime.utc(2026, 4, 1);
        final session = StockCountSession(
          id: 's1',
          title: 'جلسة الجرد السريع للمستودع المركزي',
          warehouseName: 'مستودع الرياض الرئيسي',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 2,
          countedItems: 1,
          discrepancyItems: 1,
        );
        final item = StockCountItem(
          id: 'i1',
          sessionId: 's1',
          sku: 'SKU-LONG-99887766',
          barcode: '62810000012345',
          name: 'مياه شرب معبأة طبيعية قليلة الصوديوم ٣٣٠ مل',
          subUnitFactor: 24,
          analyticalUnitFactor: 12,
          expectedBreakdown: const StockQuantityBreakdown(
            main: 12,
            sub: 5,
            analytical: 6,
          ),
          countedBreakdown: const StockQuantityBreakdown(
            main: 10,
            sub: 2,
            analytical: 1,
          ),
          isCounted: true,
          updatedAt: now,
        );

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
            items: [item],
            totalMatching: 1,
            hasMore: false,
          ),
        );
        when(
          () => repo.recordCountByBarcode(
            sessionId: 's1',
            barcode: '62810000012345',
            delta: 1,
            unit: StockCountUnitLevel.main,
          ),
        ).thenAnswer((_) async => item);

        final allFailures = <String>[];
        for (final size in viewports) {
          for (final locale in locales) {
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

            final errors = await pumpWithErrorCapture(
              tester,
              size: size,
              locale: locale,
              child: BlocProvider.value(
                value: bloc,
                child: const QuickStockCountScreen(),
              ),
              afterPump: () async {
                bloc.add(const StockCountDetailLoadRequested('s1'));
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 50));
                bloc.add(const StockCountBarcodeScanned('62810000012345'));
                bloc.add(
                  const StockCountFilterChanged(StockCountFilter.variance),
                );
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 200));
              },
            );
            unawaited(bloc.close());
            if (errors.isNotEmpty) {
              allFailures.add(
                '$size ${locale.languageCode}: ${errors.length} error(s)\n${errors.join('\n')}',
              );
            }
          }
        }
        expect(allFailures, isEmpty);
      },
    );

    testWidgets(
      'StockComparisonScreen zero overflow at 320x568 / 600x800 / 900x800 AR+EN including isResolving',
      (tester) async {
        final repo = _MockRepo();
        final now = DateTime.utc(2026, 4, 1);
        final sessionA = StockCountSession(
          id: 'sA',
          title: 'جرد الفريق الأول - مستودع المنطقة الوسطى الرئيسي',
          warehouseName: 'WH',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 1,
          countedItems: 1,
        );
        final sessionB = StockCountSession(
          id: 'sB',
          title: 'جرد الفريق الثاني - مستودع المنطقة الوسطى الرئيسي',
          warehouseName: 'WH',
          status: StockCountStatus.inProgress,
          createdAt: now,
          updatedAt: now,
          totalItems: 1,
          countedItems: 1,
        );
        final itemA = StockCountItem(
          id: 'iA',
          sessionId: 'sA',
          sku: 'SKU-CMP-001',
          barcode: '111',
          name: 'حليب طازج كامل الدسم عبوة عائلية ٢ لتر',
          subUnitFactor: 12,
          analyticalUnitFactor: 1,
          expectedBreakdown: const StockQuantityBreakdown(main: 5),
          countedBreakdown: const StockQuantityBreakdown(main: 4, sub: 6),
          isCounted: true,
          updatedAt: now,
        );
        final itemB = itemA.copyWith(
          id: 'iB',
          sessionId: 'sB',
          countedBreakdown: const StockQuantityBreakdown(main: 5),
        );

        when(() => repo.getSession('sA')).thenAnswer((_) async => sessionA);
        when(() => repo.getSession('sB')).thenAnswer((_) async => sessionB);
        when(() => repo.listItems('sA')).thenAnswer((_) async => [itemA]);
        when(() => repo.listItems('sB')).thenAnswer((_) async => [itemB]);

        final resolveGate = Completer<StockCountItem>();
        when(
          () => repo.setItemCountedBreakdown(
            itemId: any(named: 'itemId'),
            mainQty: any(named: 'mainQty'),
            subQty: any(named: 'subQty'),
            analyticalQty: any(named: 'analyticalQty'),
          ),
        ).thenAnswer((_) => resolveGate.future);

        for (final size in viewports) {
          for (final locale in locales) {
            await getIt.reset();
            final cubit = StockComparisonCubit(
              CompareStockSessionsUseCase(repo),
              SetItemCountedQtyUseCase(repo),
            );
            getIt.registerFactory<StockComparisonCubit>(() => cubit);

            final errors = await pumpWithErrorCapture(
              tester,
              size: size,
              locale: locale,
              child: const StockComparisonScreen(
                sessionIdA: 'sA',
                sessionIdB: 'sB',
              ),
              afterPump: () async {
                await tester.pump(const Duration(milliseconds: 200));
                final loaded = cubit.state as StockComparisonLoaded;
                unawaited(
                  cubit.resolveConflict(
                    row: loaded.filteredRows.first,
                    choice: ComparisonResolution.acceptA,
                  ),
                );
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 50));
              },
            );
            unawaited(cubit.close());

            expect(
              errors,
              isEmpty,
              reason: 'Overflow on StockComparisonScreen $size $locale',
            );
          }
        }
        await getIt.reset();
      },
    );
  });
}
