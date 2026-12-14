import 'package:database/database.dart';
import 'package:injectable/injectable.dart' hide Order;
import 'package:rev_sync/rev_sync.dart';

import '../../domain/entities/stock_count_item.dart';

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
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  });
  Future<({List<StockCountItemEntity> items, int totalCount})> listItemsPage({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  });
  Future<StockCountItemEntity?> getItemByUuid(String itemUuid);
  Future<StockCountItemEntity?> findItemByBarcode(
    String sessionUuid,
    String barcode,
  );
  Future<StockCountItemEntity?> findItemBySku(String sessionUuid, String sku);
  Future<StockCountItemEntity> putItem(StockCountItemEntity entity);
  Future<void> putItems(List<StockCountItemEntity> entities);
  Future<void> deleteItemsForSession(String sessionUuid);
}

@LazySingleton(as: StockCountLocalDataSource)
class ObjectBoxStockCountDataSource implements StockCountLocalDataSource {
  ObjectBoxStockCountDataSource(Store store)
    : _sessionBox = store.box<StockCountSessionEntity>(),
      _itemBox = store.box<StockCountItemEntity>();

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
        .order(StockCountItemEntity_.name)
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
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
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  }) {
    var condition = StockCountItemEntity_.sessionUuid.equals(sessionUuid);
    final q = normalizeSearchDigits(query.trim());
    if (q.isNotEmpty) {
      final queryCondition = switch (searchScope) {
        StockSearchScope.all => StockCountItemEntity_.name
            .contains(q, caseSensitive: false)
            .or(StockCountItemEntity_.sku.contains(q, caseSensitive: false))
            .or(
              StockCountItemEntity_.barcode.contains(q, caseSensitive: false),
            ),
        StockSearchScope.name => StockCountItemEntity_.name.contains(
          q,
          caseSensitive: false,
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
    if (isCountedFilter != null) {
      condition = condition.and(
        StockCountItemEntity_.isCounted.equals(isCountedFilter),
      );
    }

    final builder = _itemBox.query(condition);
    switch (sort) {
      case StockItemsSort.nameAsc:
      case StockItemsSort.varianceDesc:
        builder.order(StockCountItemEntity_.name);
      case StockItemsSort.updatedDesc:
        builder.order(
          StockCountItemEntity_.updatedAt,
          flags: Order.descending,
        );
      case StockItemsSort.uncountedFirst:
        builder
          ..order(StockCountItemEntity_.isCounted)
          ..order(StockCountItemEntity_.name);
    }
    return builder.build();
  }

  @override
  Future<List<StockCountItemEntity>> listItemsMatching({
    required String sessionUuid,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
  }) async {
    final built = _buildItemsQuery(
      sessionUuid: sessionUuid,
      query: query,
      searchScope: searchScope,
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
    bool? isCountedFilter,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  }) async {
    final built = _buildItemsQuery(
      sessionUuid: sessionUuid,
      query: query,
      searchScope: searchScope,
      isCountedFilter: isCountedFilter,
      sort: sort,
    );
    try {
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
  Future<StockCountItemEntity> putItem(StockCountItemEntity entity) async {
    await _itemBox.putAsync(entity);
    return entity;
  }

  @override
  Future<void> putItems(List<StockCountItemEntity> entities) async {
    if (entities.isEmpty) return;
    await _itemBox.putManyAsync(entities);
  }

  @override
  Future<void> deleteItemsForSession(String sessionUuid) async {
    final query = _itemBox
        .query(StockCountItemEntity_.sessionUuid.equals(sessionUuid))
        .build();
    try {
      await query.removeAsync();
    } finally {
      query.close();
    }
  }
}
