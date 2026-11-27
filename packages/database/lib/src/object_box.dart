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
    final existing = _pool[dirPath];
    if (existing != null && !existing.store.isClosed()) {
      return existing;
    }
    final store = await openStore(directory: dirPath);
    // Rows staged by an interrupted import are invisible to feature queries.
    // Drop them before the app exposes repositories; the import's final
    // ObjectBox transaction is all-or-nothing, so no domain rollback is needed.
    store.box<ImportStagedRowEntity>().removeAll();
    final instance = ObjectBox._(store, dirPath);
    _pool[dirPath] = instance;
    return instance;
  }

  /// Closes the store for [accountId] if open in the pool.
  static Future<void> closeAccountStore(String? accountId) async {
    final dirPath = await directoryForAccount(accountId);
    final existing = _pool.remove(dirPath);
    if (existing != null && !existing.store.isClosed()) {
      existing.store.close();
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
