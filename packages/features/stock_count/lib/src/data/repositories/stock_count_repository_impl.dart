import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../domain/repositories/stock_count_repository.dart';
import '../local/stock_count_entity_mapper.dart';
import '../local/stock_count_local_data_source.dart';

@LazySingleton(as: StockCountRepository)
class StockCountRepositoryImpl implements StockCountRepository {
  StockCountRepositoryImpl(this._local, this._atomic, [Uuid? uuid])
    : _uuid = uuid ?? const Uuid();

  final StockCountLocalDataSource _local;
  final AtomicWriteCoordinator _atomic;
  final Uuid _uuid;

  @override
  Future<List<StockCountSession>> listSessions() async {
    final entities = await _local.listVisibleSessions();
    if (entities.isEmpty) return const [];
    final uuids = [for (final e in entities) e.uuid];
    final allItems = await _local.listItemsForSessions(uuids);
    final bySession = <String, List<StockCountItemEntity>>{};
    for (final item in allItems) {
      bySession.putIfAbsent(item.sessionUuid, () => []).add(item);
    }
    return [
      for (final entity in entities)
        StockCountEntityMapper.sessionToDomain(
          entity,
          items: bySession[entity.uuid] ?? const [],
        ),
    ];
  }

  @override
  Future<StockCountSession?> getSession(String sessionId) async {
    final entity = await _local.getByUuid(sessionId);
    if (entity == null || entity.syncState == SyncState.pendingDelete) {
      return null;
    }
    final items = await _local.listItemsForSession(entity.uuid);
    return StockCountEntityMapper.sessionToDomain(entity, items: items);
  }

  @override
  Future<StockCountSession> createSession(CreateStockSessionInput input) async {
    final now = DateTime.now().toUtc();
    final entity = StockCountSessionEntity(
      uuid: _uuid.v4(),
      title: input.title,
      warehouseName: input.warehouseName,
      statusCode: StockCountStatus.draft.code,
      createdAt: now,
      updatedAt: now,
    );
    await _local.putNewSession(entity);
    return StockCountEntityMapper.sessionToDomain(entity);
  }

  @override
  Future<void> deleteSession(String sessionId) =>
      _local.markSessionDeleted(sessionId);

  @override
  Future<StockCountSession> finalizeSession(String sessionId) async {
    final entity = await _local.getByUuid(sessionId);
    if (entity == null || entity.syncState == SyncState.pendingDelete) {
      throw StateError('Stock count session $sessionId not found');
    }
    if (entity.statusCode == StockCountStatus.completed.code) {
      final items = await _local.listItemsForSession(sessionId);
      return StockCountEntityMapper.sessionToDomain(entity, items: items);
    }
    final now = DateTime.now().toUtc();
    entity
      ..statusCode = StockCountStatus.completed.code
      ..completedAt = now
      ..updatedAt = now;
    if (entity.syncState == SyncState.synced) {
      entity.syncState = SyncState.pendingUpdate;
    }
    await _local.put(entity);
    final items = await _local.listItemsForSession(sessionId);
    return StockCountEntityMapper.sessionToDomain(entity, items: items);
  }

  @override
  Future<List<StockCountItem>> listItems(String sessionId) async {
    final items = await _local.listItemsForSession(sessionId);
    return items.map(StockCountEntityMapper.itemToDomain).toList();
  }

  @override
  Future<StockItemsPage> listItemsPage({
    required String sessionId,
    String query = '',
    StockItemsFilter filter = StockItemsFilter.all,
    int offset = 0,
    int limit = 30,
  }) async {
    final isCountedFilter = switch (filter) {
      StockItemsFilter.all => null,
      StockItemsFilter.uncounted => false,
      StockItemsFilter.matched || StockItemsFilter.variance => true,
    };

    if (filter == StockItemsFilter.all ||
        filter == StockItemsFilter.uncounted) {
      final page = await _local.listItemsPage(
        sessionUuid: sessionId,
        query: query,
        isCountedFilter: isCountedFilter,
        offset: offset,
        limit: limit,
      );
      final mapped = page.items
          .map(StockCountEntityMapper.itemToDomain)
          .toList(growable: false);
      return StockItemsPage(
        items: mapped,
        totalMatching: page.totalCount,
        hasMore: offset + mapped.length < page.totalCount,
      );
    }

    // For matched/variance (computed across 3-tier UOM totals), page through
    // counted DB rows in bounded chunks without hydrating unmatched rows.
    final matchedItems = <StockCountItem>[];
    var cursor = 0;
    const chunkSize = 100;
    var totalScanned = 0;
    var dbTotal = 0;
    do {
      final chunk = await _local.listItemsPage(
        sessionUuid: sessionId,
        query: query,
        isCountedFilter: true,
        offset: cursor,
        limit: chunkSize,
      );
      dbTotal = chunk.totalCount;
      totalScanned += chunk.items.length;
      for (final entity in chunk.items) {
        final item = StockCountEntityMapper.itemToDomain(entity);
        final matches = filter == StockItemsFilter.matched
            ? item.varianceKind == StockVarianceKind.matched
            : item.varianceKind == StockVarianceKind.surplus ||
                  item.varianceKind == StockVarianceKind.shortage;
        if (matches) {
          matchedItems.add(item);
        }
      }
      cursor += chunkSize;
    } while (totalScanned < dbTotal);

    final slice = matchedItems.skip(offset).take(limit).toList(growable: false);
    return StockItemsPage(
      items: slice,
      totalMatching: matchedItems.length,
      hasMore: offset + slice.length < matchedItems.length,
    );
  }

  static const int _maxFactor = 100000;
  static const int _maxQty = 1 << 30;

  @override
  Future<StockCountItem> upsertItem(StockCountItemInput input) async {
    await _requireEditableSession(input.sessionId);
    final now = DateTime.now().toUtc();
    final sf = input.subUnitFactor.clamp(1, _maxFactor);
    final af = input.analyticalUnitFactor.clamp(1, _maxFactor);
    final expected = StockQuantityBreakdown(
      main: input.expectedMainQty.clamp(0, _maxQty),
      sub: input.expectedSubQty.clamp(0, _maxQty),
      analytical: input.expectedAnalyticalQty.clamp(0, _maxQty),
    ).normalize(subFactor: sf, analyticalFactor: af);
    final counted = StockQuantityBreakdown(
      main: input.countedMainQty.clamp(0, _maxQty),
      sub: input.countedSubQty.clamp(0, _maxQty),
      analytical: input.countedAnalyticalQty.clamp(0, _maxQty),
    ).normalize(subFactor: sf, analyticalFactor: af);

    final trimmedBarcode = input.barcode.trim();
    final trimmedSku = input.sku.trim();
    final existing =
        (trimmedBarcode.isNotEmpty
            ? await _local.findItemByBarcode(input.sessionId, trimmedBarcode)
            : null) ??
        (trimmedSku.isNotEmpty
            ? await _local.findItemBySku(input.sessionId, trimmedSku)
            : null);

    final entity =
        existing ??
        StockCountItemEntity(
          uuid: _uuid.v4(),
          sessionUuid: input.sessionId,
          sku: input.sku.trim(),
          barcode: input.barcode.trim(),
          name: input.name.trim(),
          unit: input.unit.trim().isEmpty ? 'pcs' : input.unit.trim(),
          subUnitFactor: sf,
          analyticalUnitFactor: af,
          expectedMainQty: expected.main,
          expectedSubQty: expected.sub,
          expectedAnalyticalQty: expected.analytical,
          countedMainQty: counted.main,
          countedSubQty: counted.sub,
          countedAnalyticalQty: counted.analytical,
          expectedQty: expected.toMainEquivalent(
            subFactor: sf,
            analyticalFactor: af,
          ),
          countedQty: counted.toMainEquivalent(
            subFactor: sf,
            analyticalFactor: af,
          ),
          isCounted: input.isCounted,
          notes: input.notes,
          updatedAt: now,
        );

    if (existing != null) {
      entity
        ..name = input.name.trim()
        ..sku = input.sku.trim()
        ..barcode = input.barcode.trim()
        ..unit = input.unit.trim().isEmpty ? 'pcs' : input.unit.trim()
        ..subUnitFactor = sf
        ..analyticalUnitFactor = af
        ..expectedMainQty = expected.main
        ..expectedSubQty = expected.sub
        ..expectedAnalyticalQty = expected.analytical
        ..countedMainQty = counted.main
        ..countedSubQty = counted.sub
        ..countedAnalyticalQty = counted.analytical
        ..expectedQty = expected.toMainEquivalent(
          subFactor: sf,
          analyticalFactor: af,
        )
        ..countedQty = counted.toMainEquivalent(
          subFactor: sf,
          analyticalFactor: af,
        )
        ..isCounted = input.isCounted
        ..notes = input.notes
        ..updatedAt = now;
    }

    await _local.putItem(entity);
    await _touchSessionInProgress(input.sessionId, now);
    return StockCountEntityMapper.itemToDomain(entity);
  }

  @override
  Future<StockCountItem?> recordCountByBarcode({
    required String sessionId,
    required String barcode,
    required double delta,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  }) async {
    await _requireEditableSession(sessionId);
    final existing =
        await _local.findItemByBarcode(sessionId, barcode) ??
        await _local.findItemBySku(sessionId, barcode);
    if (existing == null) return null;

    final now = DateTime.now().toUtc();
    _applyDeltaToEntity(existing, delta.round(), now, unit: unit);
    await _local.putItem(existing);
    await _touchSessionInProgress(sessionId, now);
    return StockCountEntityMapper.itemToDomain(existing);
  }

  @override
  Future<StockCountItem> setItemCountedBreakdown({
    required String itemId,
    required int mainQty,
    required int subQty,
    required int analyticalQty,
    String? notes,
    bool markUncounted = false,
  }) async {
    final existing = await _local.getItemByUuid(itemId);
    if (existing == null) {
      throw StateError('Stock count item $itemId not found');
    }
    await _requireEditableSession(existing.sessionUuid);
    final now = DateTime.now().toUtc();
    if (markUncounted) {
      existing
        ..countedMainQty = 0
        ..countedSubQty = 0
        ..countedAnalyticalQty = 0
        ..countedQty = 0
        ..isCounted = false
        ..notes = notes ?? existing.notes
        ..updatedAt = now;
    } else {
      final sf = existing.subUnitFactor.clamp(1, _maxFactor);
      final af = existing.analyticalUnitFactor.clamp(1, _maxFactor);
      final normalized = StockQuantityBreakdown(
        main: mainQty.clamp(0, _maxQty),
        sub: subQty.clamp(0, _maxQty),
        analytical: analyticalQty.clamp(0, _maxQty),
      ).normalize(subFactor: sf, analyticalFactor: af);

      existing
        ..countedMainQty = normalized.main
        ..countedSubQty = normalized.sub
        ..countedAnalyticalQty = normalized.analytical
        ..countedQty = normalized.toMainEquivalent(
          subFactor: sf,
          analyticalFactor: af,
        )
        ..isCounted = true
        ..notes = notes ?? existing.notes
        ..updatedAt = now;
    }
    await _local.putItem(existing);
    await _touchSessionInProgress(existing.sessionUuid, now);
    return StockCountEntityMapper.itemToDomain(existing);
  }

  @override
  Future<StockCountItem> linkBarcodeToItem({
    required String itemId,
    required String barcode,
  }) async {
    final trimmed = barcode.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(barcode, 'barcode', 'Barcode cannot be empty');
    }
    final existing = await _local.getItemByUuid(itemId);
    if (existing == null) {
      throw StateError('Stock count item $itemId not found');
    }
    await _requireEditableSession(existing.sessionUuid);
    final now = DateTime.now().toUtc();
    existing
      ..barcode = trimmed
      ..updatedAt = now;
    await _local.putItem(existing);
    await _touchSessionInProgress(existing.sessionUuid, now);
    return StockCountEntityMapper.itemToDomain(existing);
  }

  @override
  Future<int> applyBatchCounts({
    required String sessionId,
    required Map<String, double> barcodeDeltas,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  }) async {
    if (barcodeDeltas.isEmpty) return 0;
    await _requireEditableSession(sessionId);
    return _atomic.run(() async {
      final now = DateTime.now().toUtc();
      var applied = 0;
      for (final entry in barcodeDeltas.entries) {
        final code = entry.key.trim();
        if (code.isEmpty) continue;
        final existing =
            await _local.findItemByBarcode(sessionId, code) ??
            await _local.findItemBySku(sessionId, code);
        if (existing != null) {
          _applyDeltaToEntity(
            existing,
            entry.value.round(),
            now,
            unit: unit,
          );
          await _local.putItem(existing);
          applied++;
        } else {
          final qty = entry.value.round().clamp(0, _maxQty);
          await _local.putItem(
            StockCountItemEntity(
              uuid: _uuid.v4(),
              sessionUuid: sessionId,
              sku: code,
              barcode: code,
              name: code,
              countedMainQty: qty,
              countedQty: qty.toDouble(),
              isCounted: true,
              updatedAt: now,
            ),
          );
          applied++;
        }
      }
      if (applied > 0) {
        await _touchSessionInProgress(sessionId, now);
      }
      return applied;
    });
  }

  @override
  Future<int> importItems({
    required String sessionId,
    required List<StockCountItemInput> items,
  }) async {
    if (items.isEmpty) return 0;
    await _requireEditableSession(sessionId);
    return _atomic.run(() async {
      final now = DateTime.now().toUtc();
      final toSave = <StockCountItemEntity>[];
      final pendingByBarcode = <String, StockCountItemEntity>{};
      final pendingBySku = <String, StockCountItemEntity>{};

      for (final item in items) {
        final sf = item.subUnitFactor.clamp(1, _maxFactor);
        final af = item.analyticalUnitFactor.clamp(1, _maxFactor);
        final expected = StockQuantityBreakdown(
          main: item.expectedMainQty.clamp(0, _maxQty),
          sub: item.expectedSubQty.clamp(0, _maxQty),
          analytical: item.expectedAnalyticalQty.clamp(0, _maxQty),
        ).normalize(subFactor: sf, analyticalFactor: af);
        final counted = StockQuantityBreakdown(
          main: item.countedMainQty.clamp(0, _maxQty),
          sub: item.countedSubQty.clamp(0, _maxQty),
          analytical: item.countedAnalyticalQty.clamp(0, _maxQty),
        ).normalize(subFactor: sf, analyticalFactor: af);

        final trimmedBarcode = item.barcode.trim();
        final trimmedSku = item.sku.trim();

        final existing =
            (trimmedBarcode.isNotEmpty
                ? pendingByBarcode[trimmedBarcode] ??
                      await _local.findItemByBarcode(sessionId, trimmedBarcode)
                : null) ??
            (trimmedSku.isNotEmpty
                ? pendingBySku[trimmedSku] ??
                      await _local.findItemBySku(sessionId, trimmedSku)
                : null);

        if (existing != null) {
          existing
            ..name = item.name.trim()
            ..unit = item.unit.trim().isEmpty ? 'pcs' : item.unit.trim()
            ..subUnitFactor = sf
            ..analyticalUnitFactor = af
            ..expectedMainQty = expected.main
            ..expectedSubQty = expected.sub
            ..expectedAnalyticalQty = expected.analytical
            ..expectedQty = expected.toMainEquivalent(
              subFactor: sf,
              analyticalFactor: af,
            )
            ..updatedAt = now;
          if (item.isCounted) {
            existing
              ..countedMainQty = counted.main
              ..countedSubQty = counted.sub
              ..countedAnalyticalQty = counted.analytical
              ..countedQty = counted.toMainEquivalent(
                subFactor: sf,
                analyticalFactor: af,
              )
              ..isCounted = true;
          }
          if (item.notes.isNotEmpty) {
            existing.notes = item.notes;
          }
          if (!toSave.contains(existing)) {
            toSave.add(existing);
          }
          if (trimmedBarcode.isNotEmpty) pendingByBarcode[trimmedBarcode] = existing;
          if (trimmedSku.isNotEmpty) pendingBySku[trimmedSku] = existing;
        } else {
          final created = StockCountItemEntity(
            uuid: _uuid.v4(),
            sessionUuid: sessionId,
            sku: trimmedSku,
            barcode: trimmedBarcode,
            name: item.name.trim(),
            unit: item.unit.trim().isEmpty ? 'pcs' : item.unit.trim(),
            subUnitFactor: sf,
            analyticalUnitFactor: af,
            expectedMainQty: expected.main,
            expectedSubQty: expected.sub,
            expectedAnalyticalQty: expected.analytical,
            expectedQty: expected.toMainEquivalent(
              subFactor: sf,
              analyticalFactor: af,
            ),
            countedMainQty: counted.main,
            countedSubQty: counted.sub,
            countedAnalyticalQty: counted.analytical,
            countedQty: counted.toMainEquivalent(
              subFactor: sf,
              analyticalFactor: af,
            ),
            isCounted: item.isCounted,
            notes: item.notes,
            updatedAt: now,
          );
          toSave.add(created);
          if (trimmedBarcode.isNotEmpty) pendingByBarcode[trimmedBarcode] = created;
          if (trimmedSku.isNotEmpty) pendingBySku[trimmedSku] = created;
        }
      }
      await _local.putItems(toSave);
      await _touchSessionInProgress(sessionId, now);
      return toSave.length;
    });
  }

  void _applyDeltaToEntity(
    StockCountItemEntity entity,
    int delta,
    DateTime now, {
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  }) {
    final sf = entity.subUnitFactor < 1 ? 1 : entity.subUnitFactor;
    final af = entity.analyticalUnitFactor < 1
        ? 1
        : entity.analyticalUnitFactor;
    final next = StockQuantityBreakdown(
      main: entity.countedMainQty,
      sub: entity.countedSubQty,
      analytical: entity.countedAnalyticalQty,
    ).addToLevel(delta, unit, subFactor: sf, analyticalFactor: af);

    entity
      ..countedMainQty = next.main
      ..countedSubQty = next.sub
      ..countedAnalyticalQty = next.analytical
      ..countedQty = next.toMainEquivalent(
        subFactor: sf,
        analyticalFactor: af,
      )
      ..isCounted = true
      ..updatedAt = now;
  }

  Future<void> _requireEditableSession(String sessionId) async {
    final session = await _local.getByUuid(sessionId);
    if (session == null || session.syncState == SyncState.pendingDelete) {
      throw StateError('Stock count session $sessionId not found');
    }
    if (session.statusCode == StockCountStatus.completed.code) {
      throw StateError('Stock count session $sessionId is already finalized');
    }
  }

  Future<void> _touchSessionInProgress(String sessionId, DateTime now) async {
    final session = await _local.getByUuid(sessionId);
    if (session == null ||
        session.syncState == SyncState.pendingDelete ||
        session.statusCode == StockCountStatus.completed.code) {
      return;
    }
    if (session.statusCode == StockCountStatus.draft.code) {
      session.statusCode = StockCountStatus.inProgress.code;
    }
    session.updatedAt = now;
    if (session.syncState == SyncState.synced) {
      session.syncState = SyncState.pendingUpdate;
    }
    await _local.put(session);
  }
}
