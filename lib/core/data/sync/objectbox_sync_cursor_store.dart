import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox-backed [SyncCursorStore]. Kept in the same store as the synced
/// entities so a cursor advance is durable alongside the rows it accounts for.
@LazySingleton(as: SyncCursorStore)
class ObjectBoxSyncCursorStore implements SyncCursorStore {
  ObjectBoxSyncCursorStore(Store store) : _box = store.box<SyncCursorEntity>();

  final Box<SyncCursorEntity> _box;

  @override
  Future<int> read(String resource) async {
    final query = _box
        .query(SyncCursorEntity_.resource.equals(resource))
        .build();
    try {
      return (await query.findFirstAsync())?.rev ?? 0;
    } finally {
      query.close();
    }
  }

  @override
  Future<void> write(String resource, int rev) async {
    final query = _box
        .query(SyncCursorEntity_.resource.equals(resource))
        .build();
    final SyncCursorEntity? existing;
    try {
      existing = await query.findFirstAsync();
    } finally {
      query.close();
    }
    await _box.putAsync(
      existing == null
          ? SyncCursorEntity(resource: resource, rev: rev)
          : (existing..rev = rev),
    );
  }
}
