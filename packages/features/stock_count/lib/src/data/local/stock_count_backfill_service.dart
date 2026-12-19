import 'package:database/database.dart';

import 'stock_count_entity_mapper.dart';

/// Migrates legacy [StockCountSessionEntity] rows (`countersVersion < 2`) and
/// their child [StockCountItemEntity] rows in bounded batches so 500K+ item
/// databases never spike memory during schema upgrades.
class StockCountBackfillService {
  StockCountBackfillService(this._store, {this.batchSize = 2500});

  static const String cursorKey = 'stock_count_backfill_v2_last_session_id';

  final Store _store;
  final int batchSize;

  /// Runs incremental backfill across all sessions with `countersVersion < 2`.
  /// Returns the number of sessions migrated.
  Future<int> runIfNeeded() async {
    final sessionBox = _store.box<StockCountSessionEntity>();
    final itemBox = _store.box<StockCountItemEntity>();
    final cursorBox = _store.box<SyncCursorEntity>();

    final legacyQuery = sessionBox
        .query(StockCountSessionEntity_.countersVersion.lessThan(2))
        .build();
    final legacySessions = legacyQuery.find();
    legacyQuery.close();

    if (legacySessions.isEmpty) return 0;

    var migrated = 0;
    for (final session in legacySessions) {
      await _backfillSession(session, itemBox, sessionBox);
      migrated++;

      final cursorQuery = cursorBox
          .query(SyncCursorEntity_.resource.equals(cursorKey))
          .build();
      final existingCursor = cursorQuery.findFirst();
      cursorQuery.close();
      final cursor =
          existingCursor ?? SyncCursorEntity(resource: cursorKey, rev: 0);
      cursor.rev = session.id;
      cursorBox.put(cursor);
    }
    return migrated;
  }

  Future<void> _backfillSession(
    StockCountSessionEntity session,
    Box<StockCountItemEntity> itemBox,
    Box<StockCountSessionEntity> sessionBox,
  ) async {
    var total = 0;
    var counted = 0;
    var matched = 0;
    var surplus = 0;
    var shortage = 0;
    var zeroExpected = 0;
    var negativeExpected = 0;

    var offset = 0;
    while (true) {
      final pageQuery =
          itemBox
              .query(StockCountItemEntity_.sessionUuid.equals(session.uuid))
              .build()
            ..offset = offset
            ..limit = batchSize;
      final chunk = pageQuery.find();
      pageQuery.close();
      if (chunk.isEmpty) break;

      for (final item in chunk) {
        StockCountEntityMapper.populateComputedFields(item);
        total++;
        if (item.expectedTotalUnits == 0) zeroExpected++;
        if (item.expectedTotalUnits < 0) negativeExpected++;
        if (item.isCounted) {
          counted++;
          switch (item.varianceKindCode) {
            case 1:
              matched++;
            case 2:
              surplus++;
            case 3:
              shortage++;
          }
        }
      }

      _store.runInTransaction(TxMode.write, () {
        itemBox.putMany(chunk);
      });

      if (chunk.length < batchSize) break;
      offset += chunk.length;
    }

    session
      ..totalItemsCount = total
      ..countedItemsCount = counted
      ..matchedItemsCount = matched
      ..surplusItemsCount = surplus
      ..shortageItemsCount = shortage
      ..zeroExpectedItemsCount = zeroExpected
      ..negativeExpectedItemsCount = negativeExpected
      ..countersVersion = 2;
    sessionBox.put(session);
  }
}
