import 'package:database/database.dart';
import 'package:injectable/injectable.dart' hide Order;
import 'package:rev_sync/rev_sync.dart';

import '../../domain/entities/stock_count_item.dart';
import 'stock_count_backfill_service.dart';
import 'stock_count_entity_mapper.dart';

/// ObjectBox-backed local store for stock count sessions and items.
abstract interface class StockCountLocalDataSource
    implements SyncLocalStore<StockCountSessionEntity> {
  Future<List<StockCountSessionEntity>> listVisibleSessions();
  Future<StockCountSessionEntity> putNewSession(StockCountSessionEntity entity);
  Future<void> markSessionDeleted(String sessionUuid);

  Future<List<StockCountItemEntity>> listItemsForSession(String sessionUuid);
  Future<List<StockCountItemEntity>> listItemsForSessions(
    List<String> sessionUuids,
  );
  Future<List<StockCountItemEntity>> listItemsMatching({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  });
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
  });
  Future<StockCountItemEntity?> findFirstUncountedItem(String sessionUuid);
  Future<StockCountItemEntity?> getItemByUuid(String itemUuid);
  Future<StockCountItemEntity?> findItemByBarcode(
    String sessionUuid,
    String barcode,
  );
  Future<StockCountItemEntity?> findItemBySku(String sessionUuid, String sku);
  Future<StockCountItemEntity?> findItemByCode(String sessionUuid, String code);
  Future<List<StockCountItemEntity>> findItemsByKeys(
    String sessionUuid,
    List<String> sessionBarcodeKeys,
    List<String> sessionSkuKeys,
  );
  Future<StockCountItemEntity> putItem(StockCountItemEntity entity);
  Future<void> putItems(List<StockCountItemEntity> entities);
  Future<StockCountSessionEntity> materializeSessionCounters(
    StockCountSessionEntity session,
  );
  Future<void> deleteItemsForSession(String sessionUuid);
}

@LazySingleton(as: StockCountLocalDataSource)
class ObjectBoxStockCountDataSource implements StockCountLocalDataSource {
  ObjectBoxStockCountDataSource(Store store)
    : _store = store,
      _sessionBox = store.box<StockCountSessionEntity>(),
      _itemBox = store.box<StockCountItemEntity>();

  final Store _store;
  final Box<StockCountSessionEntity> _sessionBox;
  final Box<StockCountItemEntity> _itemBox;

  @override
  Future<List<StockCountSessionEntity>> listVisibleSessions() async {
    final query = _sessionBox
        .query(
          StockCountSessionEntity_.syncStateCode.notEquals(
            SyncState.pendingDelete.code,
          ),
        )
        .order(StockCountSessionEntity_.createdAt, flags: Order.descending)
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountSessionEntity?> getByUuid(String uuid) async {
    final query = _sessionBox
        .query(StockCountSessionEntity_.uuid.equals(uuid))
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountSessionEntity> putNewSession(
    StockCountSessionEntity entity,
  ) async {
    entity.syncState = SyncState.pendingCreate;
    await _sessionBox.putAsync(entity);
    return entity;
  }

  @override
  Future<void> put(StockCountSessionEntity row) async {
    await _sessionBox.putAsync(row);
  }

  @override
  Future<void> hardDelete(StockCountSessionEntity row) async {
    await _sessionBox.removeAsync(row.id);
    await deleteItemsForSession(row.uuid);
  }

  @override
  Future<void> markSessionDeleted(String sessionUuid) async {
    final existing = await getByUuid(sessionUuid);
    if (existing == null) return;
    if (existing.syncState == SyncState.pendingCreate) {
      await _sessionBox.removeAsync(existing.id);
      await deleteItemsForSession(sessionUuid);
      return;
    }
    existing
      ..syncState = SyncState.pendingDelete
      ..updatedAt = DateTime.now().toUtc();
    await _sessionBox.putAsync(existing);
  }

  @override
  Future<List<StockCountSessionEntity>> listPending() async {
    final query = _sessionBox
        .query(
          StockCountSessionEntity_.syncStateCode.notEquals(
            SyncState.synced.code,
          ),
        )
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<List<StockCountItemEntity>> listItemsForSession(
    String sessionUuid,
  ) async {
    final query = _itemBox
        .query(StockCountItemEntity_.sessionUuid.equals(sessionUuid))
        .order(StockCountItemEntity_.nameNormalized)
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  /// Streams items for [sessionUuid] using keyset cursor pagination
  /// (`id > lastId`) in O(N) total time instead of O(N^2) offset scans.
  Stream<List<StockCountItemEntity>> streamItemsForSession(
    String sessionUuid, {
    StockItemsFilter filter = StockItemsFilter.all,
    int batchSize = 2000,
  }) async* {
    var lastId = 0;
    while (true) {
      var condition = StockCountItemEntity_.sessionUuid.equals(sessionUuid);
      if (lastId > 0) {
        condition = condition.and(StockCountItemEntity_.id.greaterThan(lastId));
      }
      switch (filter) {
        case StockItemsFilter.all:
          break;
        case StockItemsFilter.matched:
          condition = condition.and(
            StockCountItemEntity_.varianceKindCode.equals(
              StockVarianceKind.matched.index,
            ),
          );
        case StockItemsFilter.surplus:
          condition = condition.and(
            StockCountItemEntity_.varianceKindCode.equals(
              StockVarianceKind.surplus.index,
            ),
          );
        case StockItemsFilter.shortage:
          condition = condition.and(
            StockCountItemEntity_.varianceKindCode.equals(
              StockVarianceKind.shortage.index,
            ),
          );
        case StockItemsFilter.variance:
          condition = condition.and(
            StockCountItemEntity_.varianceKindCode.oneOf([
              StockVarianceKind.surplus.index,
              StockVarianceKind.shortage.index,
            ]),
          );
        case StockItemsFilter.counted:
          condition = condition.and(
            StockCountItemEntity_.isCounted.equals(true),
          );
        case StockItemsFilter.uncounted:
          condition = condition.and(
            StockCountItemEntity_.isCounted.equals(false),
          );
        case StockItemsFilter.zeroExpected:
          condition = condition.and(
            StockCountItemEntity_.expectedTotalUnits.equals(0),
          );
        case StockItemsFilter.negativeExpected:
          condition = condition.and(
            StockCountItemEntity_.expectedTotalUnits.lessThan(0),
          );
      }

      final q = _itemBox
          .query(condition)
          .order(StockCountItemEntity_.id)
          .build();
      q.limit = batchSize;
      final batch = q.find();
      q.close();

      if (batch.isEmpty) break;
      yield batch;
      lastId = batch.last.id;
      if (batch.length < batchSize) break;
    }
  }

  @override
  Future<List<StockCountItemEntity>> listItemsForSessions(
    List<String> sessionUuids,
  ) async {
    if (sessionUuids.isEmpty) return const [];
    final query = _itemBox
        .query(StockCountItemEntity_.sessionUuid.oneOf(sessionUuids))
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  Query<StockCountItemEntity> _buildItemsQuery({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool positiveExpectedOnly = false,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  }) {
    var condition = StockCountItemEntity_.sessionUuid.equals(sessionUuid);
    final q = normalizeSearchDigits(query.trim());
    if (q.isNotEmpty) {
      final qNorm = normalizeStockSearchText(q);
      final queryCondition = switch (searchScope) {
        StockSearchScope.all =>
          StockCountItemEntity_.nameNormalized
              .contains(qNorm)
              .or(StockCountItemEntity_.sku.contains(q, caseSensitive: false))
              .or(
                StockCountItemEntity_.barcode.contains(q, caseSensitive: false),
              ),
        StockSearchScope.name => StockCountItemEntity_.nameNormalized.contains(
          qNorm,
        ),
        StockSearchScope.sku => StockCountItemEntity_.sku.contains(
          q,
          caseSensitive: false,
        ),
        StockSearchScope.barcode => StockCountItemEntity_.barcode.contains(
          q,
          caseSensitive: false,
        ),
      };
      condition = condition.and(queryCondition);
    }

    switch (filter) {
      case StockItemsFilter.all:
        if (isCountedFilter != null) {
          condition = condition.and(
            StockCountItemEntity_.isCounted.equals(isCountedFilter),
          );
        }
      case StockItemsFilter.matched:
        condition = condition.and(
          StockCountItemEntity_.varianceKindCode.equals(
            StockVarianceKind.matched.index,
          ),
        );
      case StockItemsFilter.surplus:
        condition = condition.and(
          StockCountItemEntity_.varianceKindCode.equals(
            StockVarianceKind.surplus.index,
          ),
        );
      case StockItemsFilter.shortage:
        condition = condition.and(
          StockCountItemEntity_.varianceKindCode.equals(
            StockVarianceKind.shortage.index,
          ),
        );
      case StockItemsFilter.variance:
        condition = condition.and(
          StockCountItemEntity_.varianceKindCode.oneOf([
            StockVarianceKind.surplus.index,
            StockVarianceKind.shortage.index,
          ]),
        );
      case StockItemsFilter.counted:
        condition = condition.and(
          StockCountItemEntity_.isCounted.equals(true),
        );
      case StockItemsFilter.uncounted:
        condition = condition.and(
          StockCountItemEntity_.isCounted.equals(false),
        );
      case StockItemsFilter.zeroExpected:
        condition = condition.and(
          StockCountItemEntity_.expectedTotalUnits.equals(0),
        );
      case StockItemsFilter.negativeExpected:
        condition = condition.and(
          StockCountItemEntity_.expectedTotalUnits.lessThan(0),
        );
    }

    if (positiveExpectedOnly &&
        filter != StockItemsFilter.zeroExpected &&
        filter != StockItemsFilter.negativeExpected) {
      condition = condition.and(
        StockCountItemEntity_.expectedTotalUnits.greaterThan(0),
      );
    }

    final builder = _itemBox.query(condition);
    switch (sort) {
      case StockItemsSort.nameAsc:
        builder.order(StockCountItemEntity_.nameNormalized);
      case StockItemsSort.varianceDesc:
        builder
          ..order(
            StockCountItemEntity_.absVarianceUnits,
            flags: Order.descending,
          )
          ..order(StockCountItemEntity_.nameNormalized);
      case StockItemsSort.updatedDesc:
        builder.order(
          StockCountItemEntity_.updatedAt,
          flags: Order.descending,
        );
      case StockItemsSort.uncountedFirst:
        builder
          ..order(StockCountItemEntity_.isCounted)
          ..order(StockCountItemEntity_.nameNormalized);
    }
    return builder.build();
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
    final built = _buildItemsQuery(
      sessionUuid: sessionUuid,
      query: query,
      searchScope: searchScope,
      filter: filter,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
    try {
      return await built.findAsync();
    } finally {
      built.close();
    }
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
    final built = _buildItemsQuery(
      sessionUuid: sessionUuid,
      query: query,
      searchScope: searchScope,
      filter: filter,
      positiveExpectedOnly: positiveExpectedOnly,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
    try {
      if (!includeTotalCount || offset > 0) {
        // Skip full count() scan on subsequent pages or when O(1) session
        // counters already provide the total; fetch limit + 1 to determine
        // hasMore without blocking the UI isolate.
        built
          ..offset = offset
          ..limit = limit + 1;
        final fetched = await built.findAsync();
        final hasMore = fetched.length > limit;
        final items = hasMore ? fetched.sublist(0, limit) : fetched;
        return (
          items: items,
          totalCount: offset + items.length + (hasMore ? 1 : 0),
        );
      }
      final totalCount = built.count();
      built
        ..offset = offset
        ..limit = limit;
      final items = await built.findAsync();
      return (items: items, totalCount: totalCount);
    } finally {
      built.close();
    }
  }

  @override
  Future<StockCountItemEntity?> findFirstUncountedItem(
    String sessionUuid,
  ) async {
    final query = _itemBox
        .query(
          StockCountItemEntity_.sessionUuid
              .equals(sessionUuid)
              .and(StockCountItemEntity_.isCounted.equals(false))
              .and(StockCountItemEntity_.expectedTotalUnits.greaterThan(0)),
        )
        .order(StockCountItemEntity_.nameNormalized)
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountItemEntity?> getItemByUuid(String itemUuid) async {
    final query = _itemBox
        .query(StockCountItemEntity_.uuid.equals(itemUuid))
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountItemEntity?> findItemByBarcode(
    String sessionUuid,
    String barcode,
  ) async {
    final query = _itemBox
        .query(
          StockCountItemEntity_.sessionUuid
              .equals(sessionUuid)
              .and(
                StockCountItemEntity_.barcode.equals(
                  barcode,
                  caseSensitive: false,
                ),
              ),
        )
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountItemEntity?> findItemBySku(
    String sessionUuid,
    String sku,
  ) async {
    final query = _itemBox
        .query(
          StockCountItemEntity_.sessionUuid
              .equals(sessionUuid)
              .and(
                StockCountItemEntity_.sku.equals(
                  sku,
                  caseSensitive: false,
                ),
              ),
        )
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountItemEntity?> findItemByCode(
    String sessionUuid,
    String code,
  ) async {
    // Fast path 1: O(1) indexed composite key lookup (`sessionUuid|normalizedCode`).
    final compositeKey = StockCountEntityMapper.buildSessionCodeKey(
      sessionUuid,
      code,
    );
    if (compositeKey.isNotEmpty) {
      final keyQuery = _itemBox
          .query(
            StockCountItemEntity_.sessionBarcodeKey
                .equals(compositeKey)
                .or(StockCountItemEntity_.sessionSkuKey.equals(compositeKey)),
          )
          .build();
      try {
        final fastMatch = await keyQuery.findFirstAsync();
        if (fastMatch != null) return fastMatch;
      } finally {
        keyQuery.close();
      }
    }

    // Fast path 2: legacy rows without backfilled composite keys.
    final exactQuery = _itemBox
        .query(
          StockCountItemEntity_.sessionUuid
              .equals(sessionUuid)
              .and(
                StockCountItemEntity_.barcode
                    .equals(code)
                    .or(StockCountItemEntity_.sku.equals(code)),
              ),
        )
        .build();
    try {
      final exact = await exactQuery.findFirstAsync();
      if (exact != null) return exact;
    } finally {
      exactQuery.close();
    }

    // Fallback: case-insensitive lookup for alphanumeric SKUs/barcodes.
    final ciQuery = _itemBox
        .query(
          StockCountItemEntity_.sessionUuid
              .equals(sessionUuid)
              .and(
                StockCountItemEntity_.barcode
                    .equals(code, caseSensitive: false)
                    .or(
                      StockCountItemEntity_.sku.equals(
                        code,
                        caseSensitive: false,
                      ),
                    ),
              ),
        )
        .build();
    try {
      return await ciQuery.findFirstAsync();
    } finally {
      ciQuery.close();
    }
  }

  @override
  Future<List<StockCountItemEntity>> findItemsByKeys(
    String sessionUuid,
    List<String> sessionBarcodeKeys,
    List<String> sessionSkuKeys,
  ) async {
    if (sessionBarcodeKeys.isEmpty && sessionSkuKeys.isEmpty) {
      return const [];
    }
    Condition<StockCountItemEntity>? condition;
    if (sessionBarcodeKeys.isNotEmpty) {
      condition = StockCountItemEntity_.sessionBarcodeKey.oneOf(
        sessionBarcodeKeys,
      );
    }
    if (sessionSkuKeys.isNotEmpty) {
      final skuCond = StockCountItemEntity_.sessionSkuKey.oneOf(sessionSkuKeys);
      condition = condition == null ? skuCond : condition.or(skuCond);
    }
    final query = _itemBox.query(condition).build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<StockCountItemEntity> putItem(StockCountItemEntity entity) async {
    await _itemBox.putAsync(entity);
    return entity;
  }

  @override
  Future<void> putItems(List<StockCountItemEntity> entities) async {
    if (entities.isEmpty) return;
    await _itemBox.putManyAsync(entities);
  }

  int _countItems(Condition<StockCountItemEntity> condition) {
    final q = _itemBox.query(condition).build();
    try {
      return q.count();
    } finally {
      q.close();
    }
  }

  @override
  Future<StockCountSessionEntity> materializeSessionCounters(
    StockCountSessionEntity session,
  ) async {
    if (session.countersVersion >= 2) return session;
    final uuid = session.uuid;
    final total = _countItems(StockCountItemEntity_.sessionUuid.equals(uuid));
    final counted = _countItems(
      StockCountItemEntity_.sessionUuid
          .equals(uuid)
          .and(StockCountItemEntity_.isCounted.equals(true)),
    );
    var matched = _countItems(
      StockCountItemEntity_.sessionUuid
          .equals(uuid)
          .and(
            StockCountItemEntity_.varianceKindCode.equals(
              StockVarianceKind.matched.index,
            ),
          ),
    );
    var surplus = _countItems(
      StockCountItemEntity_.sessionUuid
          .equals(uuid)
          .and(
            StockCountItemEntity_.varianceKindCode.equals(
              StockVarianceKind.surplus.index,
            ),
          ),
    );
    var shortage = _countItems(
      StockCountItemEntity_.sessionUuid
          .equals(uuid)
          .and(
            StockCountItemEntity_.varianceKindCode.equals(
              StockVarianceKind.shortage.index,
            ),
          ),
    );

    if (counted > (matched + surplus + shortage)) {
      // Truly legacy pre-Phase-1 rows without computed index fields: run chunked backfill.
      await StockCountBackfillService(_store).runIfNeeded();
      final refreshed = await getByUuid(uuid);
      if (refreshed != null && refreshed.countersVersion >= 2) {
        return refreshed;
      }
      matched = _countItems(
        StockCountItemEntity_.sessionUuid
            .equals(uuid)
            .and(
              StockCountItemEntity_.varianceKindCode.equals(
                StockVarianceKind.matched.index,
              ),
            ),
      );
      surplus = _countItems(
        StockCountItemEntity_.sessionUuid
            .equals(uuid)
            .and(
              StockCountItemEntity_.varianceKindCode.equals(
                StockVarianceKind.surplus.index,
              ),
            ),
      );
      shortage = _countItems(
        StockCountItemEntity_.sessionUuid
            .equals(uuid)
            .and(
              StockCountItemEntity_.varianceKindCode.equals(
                StockVarianceKind.shortage.index,
              ),
            ),
      );
    }

    final zeroExp = _countItems(
      StockCountItemEntity_.sessionUuid
          .equals(uuid)
          .and(StockCountItemEntity_.expectedTotalUnits.equals(0)),
    );
    final negExp = _countItems(
      StockCountItemEntity_.sessionUuid
          .equals(uuid)
          .and(StockCountItemEntity_.expectedTotalUnits.lessThan(0)),
    );

    session
      ..totalItemsCount = total
      ..countedItemsCount = counted
      ..matchedItemsCount = matched
      ..surplusItemsCount = surplus
      ..shortageItemsCount = shortage
      ..zeroExpectedItemsCount = zeroExp
      ..negativeExpectedItemsCount = negExp
      ..countersVersion = 2;
    await _sessionBox.putAsync(session);
    return session;
  }

  @override
  Future<void> deleteItemsForSession(String sessionUuid) async {
    const chunkSize = 2500;
    while (true) {
      final query = _itemBox
          .query(StockCountItemEntity_.sessionUuid.equals(sessionUuid))
          .build();
      try {
        query.limit = chunkSize;
        final ids = await query.findIdsAsync();
        if (ids.isEmpty) break;
        await _itemBox.removeManyAsync(ids);
      } finally {
        query.close();
      }
    }
  }
}
