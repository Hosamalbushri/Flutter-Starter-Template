import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../objectbox.g.dart';
import 'entities/import_staged_row_entity.dart';

/// Owns the lifecycle of the ObjectBox [Store]. There must be exactly one
/// store per database path per process — opening twice throws — so this is
/// constructed once per active account and closed before switching accounts.
class ObjectBox {
  ObjectBox._(this.store, this.directoryPath);

  final Store store;
  final String directoryPath;

  static final Map<String, ObjectBox> _pool = {};
  static final Map<String, Future<ObjectBox>> _opening = {};
  static final Map<String, int> _activeBorrowers = {};
  static final Set<String> _closingPaths = {};

  /// Registers an active background worker/isolate borrowing [directoryPath]
  /// so [closeAccountStore] waits before closing the underlying [Store].
  static void acquireStoreRef(String directoryPath) {
    _activeBorrowers[directoryPath] =
        (_activeBorrowers[directoryPath] ?? 0) + 1;
  }

  /// Releases a previously acquired background store reference.
  static void releaseStoreRef(String directoryPath) {
    final next = (_activeBorrowers[directoryPath] ?? 1) - 1;
    if (next <= 0) {
      _activeBorrowers.remove(directoryPath);
    } else {
      _activeBorrowers[directoryPath] = next;
    }
  }

  static String _sanitizeAccountId(String accountId) =>
      accountId.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '_');

  static Future<String> directoryForAccount(String? accountId) async {
    final docsDir = await getApplicationDocumentsDirectory();
    if (accountId == null || accountId.isEmpty) {
      return '${docsDir.path}/objectbox';
    }
    return '${docsDir.path}/objectbox_${_sanitizeAccountId(accountId)}';
  }

  static Future<ObjectBox> open({String? accountId}) async {
    final dirPath = await directoryForAccount(accountId);
    while (_closingPaths.contains(dirPath)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final existing = _pool[dirPath];
    if (existing != null && !existing.store.isClosed()) {
      return existing;
    }
    final inFlight = _opening[dirPath];
    if (inFlight != null) return inFlight;

    final openFuture = _openFresh(dirPath);
    _opening[dirPath] = openFuture;
    try {
      return await openFuture;
    } finally {
      unawaited(_opening.remove(dirPath));
    }
  }

  static Future<ObjectBox> _openFresh(String dirPath) async {
    // Default ObjectBox maxDBSizeInKB is 1 GB, which can be exceeded when
    // building new @Index()es on 100K-500K+ existing rows (OBX_ERROR 10101).
    // 4 GB only raises the virtual ceiling; data.mdb still grows on demand.
    const maxDbSize4GbInKb = 4 * 1024 * 1024;
    final store = Store.isOpen(dirPath)
        ? Store.attach(getObjectBoxModel(), dirPath)
        : await openStore(
            directory: dirPath,
            maxDBSizeInKB: maxDbSize4GbInKb,
          );
    // Rows staged by an interrupted import are invisible to feature queries.
    // Drop them before the app exposes repositories; the import's final
    // ObjectBox transaction is all-or-nothing, so no domain rollback is needed.
    store.box<ImportStagedRowEntity>().removeAll();
    final instance = ObjectBox._(store, dirPath);
    _pool[dirPath] = instance;
    return instance;
  }

  /// Closes the store for [accountId] if open in the pool, waiting for any
  /// in-flight open or borrowed background isolate references to drain.
  static Future<void> closeAccountStore(String? accountId) async {
    final dirPath = await directoryForAccount(accountId);
    _closingPaths.add(dirPath);
    try {
      final inFlight = _opening[dirPath];
      if (inFlight != null) {
        try {
          await inFlight;
        } on Object catch (_) {}
      }
      var waitCycles = 0;
      while ((_activeBorrowers[dirPath] ?? 0) > 0 && waitCycles < 150) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        waitCycles++;
      }
      final existing = _pool.remove(dirPath);
      if (existing != null && !existing.store.isClosed()) {
        existing.store.close();
      }
    } finally {
      _closingPaths.remove(dirPath);
    }
  }

  /// Permanently deletes the persisted ObjectBox directory for [accountId].
  static Future<void> deleteAccountStore(String accountId) async {
    await closeAccountStore(accountId);
    final dirPath = await directoryForAccount(accountId);
    final dir = Directory(dirPath);
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  }

  void close() {
    _pool.remove(directoryPath);
    if (!store.isClosed()) {
      store.close();
    }
  }
}
