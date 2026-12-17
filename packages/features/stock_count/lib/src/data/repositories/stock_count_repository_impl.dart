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
import '../sync/stock_count_delta_queue.dart';

@LazySingleton(as: StockCountRepository)
class StockCountRepositoryImpl implements StockCountRepository {
  StockCountRepositoryImpl(this._local, this._atomic, [Uuid? uuid])
    : _uuid = uuid ?? const Uuid();

  final StockCountLocalDataSource _local;
  final AtomicWriteCoordinator _atomic;
  final Uuid _uuid;
  final Map<String, StockCountSession> _sessionKpiCache =
      <String, StockCountSession>{};
  final StockCountDeltaQueue deltaQueue = StockCountDeltaQueue();

  void _invalidateSessionCache(String sessionId, {bool keepKpi = false}) {
    if (!keepKpi) _sessionKpiCache.remove(sessionId);
  }

  static StockVarianceKind _entityVarianceKind(StockCountItemEntity entity) {
    if (!entity.isCounted) return StockVarianceKind.uncounted;
    final v = _entityVarianceUnits(entity);
    if (v == 0) return StockVarianceKind.matched;
    return v > 0 ? StockVarianceKind.surplus : StockVarianceKind.shortage;
  }

  void _updateKpiCacheForItemChange(
    String sessionId, {
    required StockVarianceKind? oldKind,
    required StockVarianceKind newKind,
    required DateTime updatedAt,
  }) {
    final cached = _sessionKpiCache[sessionId];
    if (cached == null) return;
    if (oldKind == newKind) {
      _sessionKpiCache[sessionId] = cached.copyWith(updatedAt: updatedAt);
      return;
    }

    var total = cached.totalItems;
    var counted = cached.countedItems;
    var matched = cached.matchedItems;
    var surplus = cached.surplusItems;
    var shortage = cached.shortageItems;

    if (oldKind == null) {
      total++;
    } else {
      if (oldKind != StockVarianceKind.uncounted) counted--;
      switch (oldKind) {
        case StockVarianceKind.matched:
          matched--;
        case StockVarianceKind.surplus:
          surplus--;
        case StockVarianceKind.shortage:
          shortage--;
        case StockVarianceKind.uncounted:
          break;
      }
    }

    if (newKind != StockVarianceKind.uncounted) counted++;
    switch (newKind) {
      case StockVarianceKind.matched:
        matched++;
      case StockVarianceKind.surplus:
        surplus++;
      case StockVarianceKind.shortage:
        shortage++;
      case StockVarianceKind.uncounted:
        break;
    }

    _sessionKpiCache[sessionId] = cached.copyWith(
      status: cached.status == StockCountStatus.draft
          ? StockCountStatus.inProgress
          : cached.status,
      updatedAt: updatedAt,
      totalItems: total,
      countedItems: counted.clamp(0, total),
      matchedItems: matched.clamp(0, total),
      surplusItems: surplus.clamp(0, total),
      shortageItems: shortage.clamp(0, total),
      discrepancyItems: (surplus + shortage).clamp(0, total),
    );
  }

  void _applySessionCountersDelta(
    StockCountSessionEntity session, {
    required StockVarianceKind? oldKind,
    required StockVarianceKind newKind,
    int? oldExpectedUnits,
    required int newExpectedUnits,
  }) {
    if (session.countersVersion < 2) return;
    if (oldKind == null) {
      session.totalItemsCount++;
    } else if (oldKind != newKind) {
      if (oldKind != StockVarianceKind.uncounted &&
          session.countedItemsCount > 0) {
        session.countedItemsCount--;
      }
      switch (oldKind) {
        case StockVarianceKind.matched:
          if (session.matchedItemsCount > 0) session.matchedItemsCount--;
        case StockVarianceKind.surplus:
          if (session.surplusItemsCount > 0) session.surplusItemsCount--;
        case StockVarianceKind.shortage:
          if (session.shortageItemsCount > 0) session.shortageItemsCount--;
        case StockVarianceKind.uncounted:
          break;
      }
    }
    if (oldKind != newKind) {
      if (newKind != StockVarianceKind.uncounted) {
        session.countedItemsCount++;
      }
      switch (newKind) {
        case StockVarianceKind.matched:
          session.matchedItemsCount++;
        case StockVarianceKind.surplus:
          session.surplusItemsCount++;
        case StockVarianceKind.shortage:
          session.shortageItemsCount++;
        case StockVarianceKind.uncounted:
          break;
      }
    }
    if (oldExpectedUnits == null) {
      if (newExpectedUnits == 0) session.zeroExpectedItemsCount++;
      if (newExpectedUnits < 0) session.negativeExpectedItemsCount++;
    } else if ((oldExpectedUnits == 0) != (newExpectedUnits == 0) ||
        (oldExpectedUnits < 0) != (newExpectedUnits < 0)) {
      if (oldExpectedUnits == 0 && session.zeroExpectedItemsCount > 0) {
        session.zeroExpectedItemsCount--;
      }
      if (oldExpectedUnits < 0 && session.negativeExpectedItemsCount > 0) {
        session.negativeExpectedItemsCount--;
      }
      if (newExpectedUnits == 0) session.zeroExpectedItemsCount++;
      if (newExpectedUnits < 0) session.negativeExpectedItemsCount++;
    }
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
    final materialized = <StockCountSessionEntity>[];
    for (final entity in entities) {
      if (entity.countersVersion < 2) {
        materialized.add(await _local.materializeSessionCounters(entity));
      } else {
        materialized.add(entity);
      }
    }
    return [
      for (final entity in materialized)
        StockCountEntityMapper.sessionToDomain(entity),
    ];
  }

  @override
  Future<StockCountSession?> getSession(String sessionId) async {
    final cached = _sessionKpiCache[sessionId];
    if (cached != null) return cached;
    var entity = await _local.getByUuid(sessionId);
    if (entity == null || entity.syncState == SyncState.pendingDelete) {
      return null;
    }
    if (entity.countersVersion < 2) {
      entity = await _local.materializeSessionCounters(entity);
    }
    final session = StockCountEntityMapper.sessionToDomain(entity);
    _sessionKpiCache[sessionId] = session;
    return session;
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
      countersVersion: 2,
      isBlindCount: input.isBlindCount,
      lockPinHash: input.lockPinHash,
    );
    await _local.putNewSession(entity);
    return StockCountEntityMapper.sessionToDomain(entity);
  }

  @override
  Future<StockCountSession> setSessionBlindMode({
    required String sessionId,
    required bool isBlindCount,
    String? lockPinHash,
  }) async {
    final entity = await _local.getByUuid(sessionId);
    if (entity == null || entity.syncState == SyncState.pendingDelete) {
      throw StateError('Stock count session $sessionId not found');
    }
    entity
      ..isBlindCount = isBlindCount
      ..lockPinHash = lockPinHash ?? entity.lockPinHash
      ..updatedAt = DateTime.now().toUtc();
    if (entity.syncState == SyncState.synced) {
      entity.syncState = SyncState.pendingUpdate;
    }
    await _local.put(entity);
    _invalidateSessionCache(sessionId);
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
      if (entity.countersVersion >= 2) {
        return StockCountEntityMapper.sessionToDomain(entity);
      }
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
    if (entity.countersVersion >= 2) {
      return StockCountEntityMapper.sessionToDomain(entity);
    }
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
    bool positiveExpectedOnly = false,
    bool includeTotalCount = true,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 0 ? 0 : limit;
    final page = await _local.listItemsPage(
      sessionUuid: sessionId,
      query: query,
      searchScope: searchScope,
      filter: filter,
      positiveExpectedOnly: positiveExpectedOnly,
      includeTotalCount: includeTotalCount,
      sort: sort,
      offset: safeOffset,
      limit: safeLimit,
    );
    final mapped = page.items
        .map(StockCountEntityMapper.itemToDomain)
        .toList(growable: false);
    return StockItemsPage(
      items: mapped,
      totalMatching: page.totalCount,
      hasMore: safeOffset + mapped.length < page.totalCount,
    );
  }

  @override
  Future<StockCountItem?> findFirstUncountedItem(String sessionId) async {
    final entity = await _local.findFirstUncountedItem(sessionId);
    return entity == null ? null : StockCountEntityMapper.itemToDomain(entity);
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
      main: input.expectedMainQty.clamp(-_maxQty, _maxQty),
      sub: input.expectedSubQty.clamp(-_maxQty, _maxQty),
      analytical: input.expectedAnalyticalQty.clamp(-_maxQty, _maxQty),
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

    final oldKind = existing == null ? null : _entityVarianceKind(existing);
    final oldExpectedUnits = existing?.expectedTotalUnits;

    StockCountEntityMapper.populateComputedFields(entity);
    await _local.putItem(entity);
    _applySessionCountersDelta(
      session,
      oldKind: oldKind,
      newKind: _entityVarianceKind(entity),
      oldExpectedUnits: oldExpectedUnits,
      newExpectedUnits: entity.expectedTotalUnits,
    );
    await _touchSessionInProgress(session, now);
    _invalidateSessionCache(input.sessionId);
    return StockCountEntityMapper.itemToDomain(entity);
  }

  Future<StockCountItemEntity?> _findItemByCandidates(
    String sessionId,
    String code,
  ) async {
    for (final candidate in expandBarcodeLookupCandidates(code)) {
      final found = await _local.findItemByCode(sessionId, candidate);
      if (found != null) return found;
    }
    return null;
  }

  @override
  Future<StockCountItem?> recordCountByBarcode({
    required String sessionId,
    required String barcode,
    required double delta,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  }) async {
    final code = normalizeSearchDigits(barcode.trim());
    if (code.isEmpty) return null;
    final session = await _requireEditableSession(sessionId);
    final existing = await _findItemByCandidates(sessionId, code);
    if (existing == null) return null;
    if (delta.round() == 0) {
      return StockCountEntityMapper.itemToDomain(existing);
    }

    final oldKind = _entityVarianceKind(existing);
    final now = DateTime.now().toUtc();
    _applyDeltaToEntity(existing, delta.round(), now, unit: unit);
    StockCountEntityMapper.populateComputedFields(existing);
    await _local.putItem(existing);
    deltaQueue.enqueue(
      StockCountDeltaEntry(
        idempotencyKey: _uuid.v4(),
        sessionId: sessionId,
        itemId: existing.uuid,
        barcode: code,
        deltaUnits: delta.round(),
        unitLevel: unit,
        scannedAt: now,
      ),
    );
    _applySessionCountersDelta(
      session,
      oldKind: oldKind,
      newKind: _entityVarianceKind(existing),
      oldExpectedUnits: existing.expectedTotalUnits,
      newExpectedUnits: existing.expectedTotalUnits,
    );
    await _touchSessionInProgress(session, now);
    _updateKpiCacheForItemChange(
      sessionId,
      oldKind: oldKind,
      newKind: _entityVarianceKind(existing),
      updatedAt: now,
    );
    _invalidateSessionCache(sessionId, keepKpi: true);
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
    final oldKind = _entityVarianceKind(existing);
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
    StockCountEntityMapper.populateComputedFields(existing);
    await _local.putItem(existing);
    _applySessionCountersDelta(
      session,
      oldKind: oldKind,
      newKind: _entityVarianceKind(existing),
      oldExpectedUnits: existing.expectedTotalUnits,
      newExpectedUnits: existing.expectedTotalUnits,
    );
    await _touchSessionInProgress(session, now);
    _updateKpiCacheForItemChange(
      existing.sessionUuid,
      oldKind: oldKind,
      newKind: _entityVarianceKind(existing),
      updatedAt: now,
    );
    _invalidateSessionCache(existing.sessionUuid, keepKpi: true);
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
    final oldKind = _entityVarianceKind(existing);
    final now = DateTime.now().toUtc();
    existing
      ..barcode = trimmed
      ..updatedAt = now;
    StockCountEntityMapper.populateComputedFields(existing);
    await _local.putItem(existing);
    await _touchSessionInProgress(session, now);
    _updateKpiCacheForItemChange(
      existing.sessionUuid,
      oldKind: oldKind,
      newKind: _entityVarianceKind(existing),
      updatedAt: now,
    );
    _invalidateSessionCache(existing.sessionUuid, keepKpi: true);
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
      final byLookupKey = <String, StockCountItemEntity>{};
      final toSaveByUuid = <String, StockCountItemEntity>{};
      var applied = 0;
      for (final entry in barcodeDeltas.entries) {
        final code = normalizeSearchDigits(entry.key.trim());
        if (code.isEmpty) continue;
        final lookupKey = code.toLowerCase();
        var existing = byLookupKey[lookupKey];
        existing ??= await _findItemByCandidates(sessionId, code);
        if (existing != null) {
          final oldKind = _entityVarianceKind(existing);
          _applyDeltaToEntity(
            existing,
            entry.value.round(),
            now,
            unit: unit,
          );
          StockCountEntityMapper.populateComputedFields(existing);
          _applySessionCountersDelta(
            session,
            oldKind: oldKind,
            newKind: _entityVarianceKind(existing),
            oldExpectedUnits: existing.expectedTotalUnits,
            newExpectedUnits: existing.expectedTotalUnits,
          );
          byLookupKey[lookupKey] = existing;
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
          StockCountEntityMapper.populateComputedFields(created);
          _applySessionCountersDelta(
            session,
            oldKind: null,
            newKind: _entityVarianceKind(created),
            oldExpectedUnits: null,
            newExpectedUnits: created.expectedTotalUnits,
          );
          toSaveByUuid[created.uuid] = created;
          byLookupKey[lookupKey] = created;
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
      final skipPreload =
          session.countersVersion >= 2 && session.totalItemsCount == 0;
      late final List<StockCountItemEntity> existingItems;
      if (skipPreload) {
        existingItems = const <StockCountItemEntity>[];
      } else {
        final barcodeKeys = <String>[];
        final skuKeys = <String>[];
        for (final item in items) {
          final bKey = StockCountEntityMapper.buildSessionCodeKey(
            sessionId,
            item.barcode,
          );
          if (bKey.isNotEmpty) barcodeKeys.add(bKey);
          final sKey = StockCountEntityMapper.buildSessionCodeKey(
            sessionId,
            item.sku,
          );
          if (sKey.isNotEmpty) skuKeys.add(sKey);
        }
        existingItems = await _local.findItemsByKeys(
          sessionId,
          barcodeKeys,
          skuKeys,
        );
      }
      final byBarcode = <String, StockCountItemEntity>{};
      final bySku = <String, StockCountItemEntity>{};
      for (final existing in existingItems) {
        final b = existing.barcode.trim().toLowerCase();
        final s = existing.sku.trim().toLowerCase();
        if (b.isNotEmpty) byBarcode.putIfAbsent(b, () => existing);
        if (s.isNotEmpty) bySku.putIfAbsent(s, () => existing);
      }
      final toSaveByUuid = <String, StockCountItemEntity>{};
      final oldKindByUuid = <String, StockVarianceKind?>{};
      final oldExpectedByUuid = <String, int?>{};

      for (final item in items) {
        final sf = item.subUnitFactor.clamp(1, _maxFactor);
        final af = item.analyticalUnitFactor.clamp(1, _maxFactor);
        final expected = StockQuantityBreakdown(
          main: item.expectedMainQty.clamp(-_maxQty, _maxQty),
          sub: item.expectedSubQty.clamp(-_maxQty, _maxQty),
          analytical: item.expectedAnalyticalQty.clamp(-_maxQty, _maxQty),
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
          oldKindByUuid.putIfAbsent(
            existing.uuid,
            () => _entityVarianceKind(existing),
          );
          oldExpectedByUuid.putIfAbsent(
            existing.uuid,
            () => existing.expectedTotalUnits,
          );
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
          oldKindByUuid[created.uuid] = null;
          oldExpectedByUuid[created.uuid] = null;
          if (barcodeKey.isNotEmpty) byBarcode[barcodeKey] = created;
          if (skuKey.isNotEmpty) bySku[skuKey] = created;
        }
      }
      final toSave = toSaveByUuid.values.toList(growable: false);
      toSave.forEach(StockCountEntityMapper.populateComputedFields);
      for (final saved in toSave) {
        _applySessionCountersDelta(
          session,
          oldKind: oldKindByUuid[saved.uuid],
          newKind: _entityVarianceKind(saved),
          oldExpectedUnits: oldExpectedByUuid[saved.uuid],
          newExpectedUnits: saved.expectedTotalUnits,
        );
      }
      const chunkSize = 2500;
      if (toSave.length <= chunkSize) {
        await _local.putItems(toSave);
      } else {
        for (var i = 0; i < toSave.length; i += chunkSize) {
          final end = (i + chunkSize) > toSave.length
              ? toSave.length
              : i + chunkSize;
          await _local.putItems(toSave.sublist(i, end));
        }
      }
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
