import 'package:architecture/architecture.dart';
import '../entities/collection.dart';

abstract interface class CollectionsRepository {
  Future<Result<List<Collection>>> list();

  /// Reads the local store without triggering a background sync.
  ///
  /// Used for re-reads that follow a sync cycle, so reloading the freshly
  /// pulled data does not kick off yet another sync.
  Future<Result<List<Collection>>> listLocal();
  Future<Result<Collection>> get(String id);
  Future<Result<Collection>> create(CollectionInput input);
  Future<Result<Collection>> update(String id, CollectionInput input);
  Future<Result<void>> delete(String id);
}

/// Optional repository capability used by imports to defer synchronization
/// until the whole local batch succeeds or has been compensated.
abstract interface class CollectionsImportBatchRepository {
  void beginImportBatch();
  void endImportBatch({required bool successful});
}

/// Optional signal for import paths that write target entities in one native
/// transaction instead of calling repository CRUD methods.
// ignore: one_member_abstracts
abstract interface class CollectionsImportDirtyMarker {
  void markImportDirty();
}
