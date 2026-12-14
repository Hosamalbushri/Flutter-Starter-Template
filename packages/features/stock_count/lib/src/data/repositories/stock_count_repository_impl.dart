import 'dart:isolate';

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

typedef _PageCacheKey = ({
  String sessionId,
  String query,
  StockSearchScope searchScope,
  StockItemsFilter filter,
  StockItemsSort sort,
});

@LazySingleton(as: StockCountRepository)
class StockCountRepositoryImpl implements StockCountRepository {
  StockCountRepositoryImpl(this._local, this._atomic, [Uuid? uuid])
    : _uuid = uuid ?? const Uuid();

  static const int _maxQueryCacheEntries = 16;

  final StockCountLocalDataSource _local;
  final AtomicWriteCoordinator _atomic;
  final Uuid _uuid;
  final Map<_PageCacheKey, List<StockCountItemEntity>> _queryCache = {};
  final Map<String, int> _sessionCacheEpoch = <String, int>{};

  void _invalidateSessionCache(String sessionId) {
    _sessionCacheEpoch[sessionId] = (_sessionCacheEpoch[sessionId] ?? 0) + 1;
    _queryCache.removeWhere((key, _) => key.sessionId == sessionId);
  }

  static int _entityVarianceUnits(StockCountItemEntity entity) {
    final sf = entity.subUnitFactor < 1 ? 1 : entity.subUnitFactor;
    final af = entity.analyticalUnitFactor < 1
        ? 1
        : entity.analyticalUnitFactor;
    final perMain = sf * af;
    final expectedUnits =
        (entity.expectedMainQty * perMain) +
        (entity.expectedSubQty * af) +
        entity.expectedAnalyticalQty;
    final countedUnits =
        (entity.countedMainQty * perMain) +
        (entity.countedSubQty * af) +
        entity.countedAnalyticalQty;
    return countedUnits - expectedUnits;
  }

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
  Future<void> deleteSession(String sessionId) async {
    _invalidateSessionCache(sessionId);
    await _local.markSessionDeleted(sessionId);
  }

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
    _invalidateSessionCache(sessionId);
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
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  }) async {
    final isCountedFilter = switch (filter) {
      StockItemsFilter.all => null,
      StockItemsFilter.uncounted => false,
      StockItemsFilter.matched ||
      StockItemsFilter.surplus ||
      StockItemsFilter.shortage ||
      StockItemsFilter.variance => true,
    };

    if ((filter == StockItemsFilter.all ||
            filter == StockItemsFilter.uncounted) &&
        sort != StockItemsSort.varianceDesc) {
      final page = await _local.listItemsPage(
        sessionUuid: sessionId,
        query: query,
        searchScope: searchScope,
        isCountedFilter: isCountedFilter,
        sort: sort,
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

    // For matched/variance or varianceDesc sort (computed across 3-tier UOM totals),
    // fetch matching rows once on cache miss and cache the filtered/sorted entities.
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 0 ? 0 : limit;
    final cacheKey = (
      sessionId: sessionId,
      query: normalizeSearchDigits(query.trim()).toLowerCase(),
      searchScope: searchScope,
      filter: filter,
      sort: sort,
    );
    var matchedEntities = _queryCache[cacheKey];
    if (matchedEntities == null) {
      final startEpoch = _sessionCacheEpoch[sessionId] ?? 0;
      final allMatching = await _local.listItemsMatching(
        sessionUuid: sessionId,
        query: query,
        searchScope: searchScope,
        isCountedFilter: isCountedFilter,
        sort: sort,
      );
      final filtered = switch (filter) {
        StockItemsFilter.all || StockItemsFilter.uncounted =>
          allMatching.toList(),
        StockItemsFilter.matched => [
          for (final entity in allMatching)
            if (entity.isCounted && _entityVarianceUnits(entity) == 0) entity,
        ],
        StockItemsFilter.surplus => [
          for (final entity in allMatching)
            if (entity.isCounted && _entityVarianceUnits(entity) > 0) entity,
        ],
        StockItemsFilter.shortage => [
          for (final entity in allMatching)
            if (entity.isCounted && _entityVarianceUnits(entity) < 0) entity,
        ],
        StockItemsFilter.variance => [
          for (final entity in allMatching)
            if (entity.isCounted && _entityVarianceUnits(entity) != 0) entity,
        ],
      };

      if (sort == StockItemsSort.varianceDesc) {
        final keyed = [
          for (var i = 0; i < filtered.length; i++)
            (
              index: i,
              absVariance: _entityVarianceUnits(filtered[i]).abs(),
              nameLower: filtered[i].name.toLowerCase(),
              name: filtered[i].name,
            ),
        ];
        final sorted =
            !const bool.fromEnvironment('dart.library.js_interop') &&
                keyed.length > 500
            ? await Isolate.run(() => _sortVarianceEntries(keyed))
            : _sortVarianceEntries(keyed);
        matchedEntities = [for (final entry in sorted) filtered[entry.index]];
      } else {
        matchedEntities = filtered;
      }

      if ((_sessionCacheEpoch[sessionId] ?? 0) == startEpoch) {
        if (_queryCache.length >= _maxQueryCacheEntries) {
          _queryCache.remove(_queryCache.keys.first);
        }
        _queryCache[cacheKey] = matchedEntities;
      }
    }

    final slice = matchedEntities
        .skip(safeOffset)
        .take(safeLimit)
        .map(StockCountEntityMapper.itemToDomain)
        .toList(growable: false);
    return StockItemsPage(
      items: slice,
      totalMatching: matchedEntities.length,
      hasMore: safeOffset + slice.length < matchedEntities.length,
    );
  }

  static List<({int index, int absVariance, String nameLower, String name})>
  _sortVarianceEntries(
    List<({int index, int absVariance, String nameLower, String name})> entries,
  ) {
    entries.sort((a, b) {
      final cmp = b.absVariance.compareTo(a.absVariance);
      if (cmp != 0) return cmp;
      final nameCmp = a.nameLower.compareTo(b.nameLower);
      if (nameCmp != 0) return nameCmp;
      return a.name.compareTo(b.name);
    });
    return entries;
  }

  static const int _maxFactor = 100000;
  static const int _maxQty = 1 << 30;

  @override
  Future<StockCountItem> upsertItem(StockCountItemInput input) async {
    final session = await _requireEditableSession(input.sessionId);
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
    await _touchSessionInProgress(session, now);
    _invalidateSessionCache(input.sessionId);
    return StockCountEntityMapper.itemToDomain(entity);
  }

  @override
  Future<StockCountItem?> recordCountByBarcode({
    required String sessionId,
    required String barcode,
    required double delta,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  }) async {
    final code = barcode.trim();
    if (code.isEmpty) return null;
    final session = await _requireEditableSession(sessionId);
    final existing =
        await _local.findItemByBarcode(sessionId, code) ??
        await _local.findItemBySku(sessionId, code);
    if (existing == null) return null;

    final now = DateTime.now().toUtc();
    _applyDeltaToEntity(existing, delta.round(), now, unit: unit);
    await _local.putItem(existing);
    await _touchSessionInProgress(session, now);
    _invalidateSessionCache(sessionId);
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
    final session = await _requireEditableSession(existing.sessionUuid);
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
    await _touchSessionInProgress(session, now);
    _invalidateSessionCache(existing.sessionUuid);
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
    final session = await _requireEditableSession(existing.sessionUuid);
    final now = DateTime.now().toUtc();
    existing
      ..barcode = trimmed
      ..updatedAt = now;
    await _local.putItem(existing);
    await _touchSessionInProgress(session, now);
    _invalidateSessionCache(existing.sessionUuid);
    return StockCountEntityMapper.itemToDomain(existing);
  }

  @override
  Future<int> applyBatchCounts({
    required String sessionId,
    required Map<String, double> barcodeDeltas,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  }) async {
    if (barcodeDeltas.isEmpty) return 0;
    final session = await _requireEditableSession(sessionId);
    return _atomic.run(() async {
      final now = DateTime.now().toUtc();
      final existingItems = await _local.listItemsForSession(sessionId);
      final byBarcode = <String, StockCountItemEntity>{};
      final bySku = <String, StockCountItemEntity>{};
      for (final item in existingItems) {
        final b = item.barcode.trim().toLowerCase();
        final s = item.sku.trim().toLowerCase();
        if (b.isNotEmpty) byBarcode.putIfAbsent(b, () => item);
        if (s.isNotEmpty) bySku.putIfAbsent(s, () => item);
      }

      final toSaveByUuid = <String, StockCountItemEntity>{};
      var applied = 0;
      for (final entry in barcodeDeltas.entries) {
        final code = entry.key.trim();
        if (code.isEmpty) continue;
        final lookupKey = code.toLowerCase();
        final existing = byBarcode[lookupKey] ?? bySku[lookupKey];
        if (existing != null) {
          _applyDeltaToEntity(
            existing,
            entry.value.round(),
            now,
            unit: unit,
          );
          toSaveByUuid[existing.uuid] = existing;
          applied++;
        } else {
          final qty = entry.value.round().clamp(0, _maxQty);
          final created = StockCountItemEntity(
            uuid: _uuid.v4(),
            sessionUuid: sessionId,
            sku: code,
            barcode: code,
            name: code,
            countedMainQty: qty,
            countedQty: qty.toDouble(),
            isCounted: true,
            updatedAt: now,
          );
          toSaveByUuid[created.uuid] = created;
          byBarcode[lookupKey] = created;
          bySku[lookupKey] = created;
          applied++;
        }
      }
      if (toSaveByUuid.isNotEmpty) {
        await _local.putItems(toSaveByUuid.values.toList(growable: false));
        await _touchSessionInProgress(session, now);
        _invalidateSessionCache(sessionId);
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
    final session = await _requireEditableSession(sessionId);
    return _atomic.run(() async {
      final now = DateTime.now().toUtc();
      final existingItems = await _local.listItemsForSession(sessionId);
      final byBarcode = <String, StockCountItemEntity>{};
      final bySku = <String, StockCountItemEntity>{};
      for (final existing in existingItems) {
        final b = existing.barcode.trim().toLowerCase();
        final s = existing.sku.trim().toLowerCase();
        if (b.isNotEmpty) byBarcode.putIfAbsent(b, () => existing);
        if (s.isNotEmpty) bySku.putIfAbsent(s, () => existing);
      }
      final toSaveByUuid = <String, StockCountItemEntity>{};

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
        final barcodeKey = trimmedBarcode.toLowerCase();
        final skuKey = trimmedSku.toLowerCase();

        final existing =
            (barcodeKey.isNotEmpty ? byBarcode[barcodeKey] : null) ??
            (skuKey.isNotEmpty ? bySku[skuKey] : null);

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
          toSaveByUuid[existing.uuid] = existing;
          if (barcodeKey.isNotEmpty) byBarcode[barcodeKey] = existing;
          if (skuKey.isNotEmpty) bySku[skuKey] = existing;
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
          toSaveByUuid[created.uuid] = created;
          if (barcodeKey.isNotEmpty) byBarcode[barcodeKey] = created;
          if (skuKey.isNotEmpty) bySku[skuKey] = created;
        }
      }
      final toSave = toSaveByUuid.values.toList(growable: false);
      await _local.putItems(toSave);
      await _touchSessionInProgress(session, now);
      _invalidateSessionCache(sessionId);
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

  Future<StockCountSessionEntity> _requireEditableSession(
    String sessionId,
  ) async {
    final session = await _local.getByUuid(sessionId);
    if (session == null || session.syncState == SyncState.pendingDelete) {
      throw StateError('Stock count session $sessionId not found');
    }
    if (session.statusCode == StockCountStatus.completed.code) {
      throw StateError('Stock count session $sessionId is already finalized');
    }
    return session;
  }

  Future<void> _touchSessionInProgress(
    StockCountSessionEntity session,
    DateTime now,
  ) async {
    if (session.syncState == SyncState.pendingDelete ||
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
