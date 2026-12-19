import 'package:flutter/foundation.dart';

import '../models/barcode_qr_models.dart';

/// Whether a history entry originated from scanning or generation.
enum BarcodeHistorySource { scanned, generated }

/// A single recorded barcode/QR scan or generation event.
@immutable
class BarcodeHistoryEntry {
  const BarcodeHistoryEntry({
    required this.id,
    required this.rawValue,
    required this.source,
    required this.createdAt,
    this.format,
  });

  final String id;
  final String rawValue;
  final BarcodeCodeFormat? format;
  final BarcodeHistorySource source;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BarcodeHistoryEntry &&
          id == other.id &&
          rawValue == other.rawValue &&
          format == other.format &&
          source == other.source &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(id, rawValue, format, source, createdAt);
}

/// Optional contract for recording and querying barcode/QR history.
/// Features may use [InMemoryBarcodeHistoryStore] or bind a persistent
/// ObjectBox/Drift implementation.
abstract interface class BarcodeHistoryStore implements Listenable {
  List<BarcodeHistoryEntry> get entries;

  Future<void> add(BarcodeHistoryEntry entry);

  Future<void> remove(String id);

  Future<void> clear();

  List<BarcodeHistoryEntry> search(String query);
}

/// Default bounded in-memory implementation of [BarcodeHistoryStore].
class InMemoryBarcodeHistoryStore extends ChangeNotifier
    implements BarcodeHistoryStore {
  InMemoryBarcodeHistoryStore({this.maxEntries = 100});

  final int maxEntries;
  final List<BarcodeHistoryEntry> _entries = [];

  @override
  List<BarcodeHistoryEntry> get entries => List.unmodifiable(_entries);

  @override
  Future<void> add(BarcodeHistoryEntry entry) async {
    _entries.removeWhere((e) => e.id == entry.id);
    _entries.insert(0, entry);
    if (_entries.length > maxEntries) {
      _entries.removeRange(maxEntries, _entries.length);
    }
    notifyListeners();
  }

  @override
  Future<void> remove(String id) async {
    _entries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  @override
  Future<void> clear() async {
    if (_entries.isEmpty) return;
    _entries.clear();
    notifyListeners();
  }

  @override
  List<BarcodeHistoryEntry> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return entries;
    return _entries
        .where(
          (e) =>
              e.rawValue.toLowerCase().contains(q) ||
              (e.format?.label.toLowerCase().contains(q) ?? false),
        )
        .toList(growable: false);
  }
}
