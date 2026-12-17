import 'package:flutter/foundation.dart';

import '../../domain/entities/stock_quantity_breakdown.dart';

/// An immutable, idempotent additive quantity delta recorded locally during
/// offline/rapid stock counting.
@immutable
class StockCountDeltaEntry {
  const StockCountDeltaEntry({
    required this.idempotencyKey,
    required this.sessionId,
    required this.itemId,
    required this.barcode,
    required this.deltaUnits,
    required this.unitLevel,
    required this.scannedAt,
  });

  factory StockCountDeltaEntry.fromJson(Map<String, Object?> json) {
    final unitRaw = json['unitLevel']?.toString();
    final unit = StockCountUnitLevel.values.firstWhere(
      (u) => u.name == unitRaw,
      orElse: () => StockCountUnitLevel.main,
    );
    return StockCountDeltaEntry(
      idempotencyKey: json['idempotencyKey']?.toString() ?? '',
      sessionId: json['sessionId']?.toString() ?? '',
      itemId: json['itemId']?.toString() ?? '',
      barcode: json['barcode']?.toString() ?? '',
      deltaUnits: (json['deltaUnits'] as num?)?.toInt() ?? 0,
      unitLevel: unit,
      scannedAt:
          DateTime.tryParse(json['scannedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  final String idempotencyKey;
  final String sessionId;
  final String itemId;
  final String barcode;
  final int deltaUnits;
  final StockCountUnitLevel unitLevel;
  final DateTime scannedAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'idempotencyKey': idempotencyKey,
    'sessionId': sessionId,
    'itemId': itemId,
    'barcode': barcode,
    'deltaUnits': deltaUnits,
    'unitLevel': unitLevel.name,
    'scannedAt': scannedAt.toUtc().toIso8601String(),
  };
}

/// In-memory & idempotent batch queue for offline-first additive stock deltas.
///
/// Deduplicates identical [StockCountDeltaEntry.idempotencyKey] submissions so
/// network retries never double-count inventory.
class StockCountDeltaQueue {
  final List<StockCountDeltaEntry> _pending = [];
  final Set<String> _seenKeys = <String>{};

  List<StockCountDeltaEntry> get pending => List.unmodifiable(_pending);

  bool enqueue(StockCountDeltaEntry entry) {
    if (entry.idempotencyKey.isEmpty ||
        !_seenKeys.add(entry.idempotencyKey)) {
      return false;
    }
    _pending.add(entry);
    return true;
  }

  /// Flushes pending deltas grouped by session using [sender]. Only removes
  /// entries after [sender] succeeds.
  Future<int> flush(
    Future<void> Function(
      String sessionId,
      List<StockCountDeltaEntry> batch,
      String batchIdempotencyKey,
    )
    sender,
  ) async {
    if (_pending.isEmpty) return 0;

    final bySession = <String, List<StockCountDeltaEntry>>{};
    for (final entry in _pending) {
      bySession.putIfAbsent(entry.sessionId, () => []).add(entry);
    }

    var flushed = 0;
    for (final mapEntry in bySession.entries) {
      final sessionId = mapEntry.key;
      final batch = List<StockCountDeltaEntry>.unmodifiable(mapEntry.value);
      final batchKey = batch.map((e) => e.idempotencyKey).join(',');
      await sender(sessionId, batch, batchKey);
      final flushedKeys = {for (final e in batch) e.idempotencyKey};
      _pending.removeWhere((e) => flushedKeys.contains(e.idempotencyKey));
      flushed += batch.length;
    }
    return flushed;
  }
}
