import 'package:core_settings/core_settings.dart';
import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox-backed local store and [PackageSettingsLocalSyncBridge] for
/// synchronized per-package settings.
abstract interface class PackageSettingsLocalDataSource
    implements
        SyncLocalStore<PackageSettingsEntity>,
        PackageSettingsLocalSyncBridge {}

/// ObjectBox implementation of [PackageSettingsLocalDataSource].
@LazySingleton(as: PackageSettingsLocalDataSource)
class ObjectBoxPackageSettingsDataSource
    implements PackageSettingsLocalDataSource {
  /// Creates an [ObjectBoxPackageSettingsDataSource].
  ObjectBoxPackageSettingsDataSource(Store store)
    : _box = store.box<PackageSettingsEntity>();

  final Box<PackageSettingsEntity> _box;

  @override
  String? readPayloadJson(String packageId) {
    final query = _box
        .query(PackageSettingsEntity_.packageId.equals(packageId))
        .build();
    try {
      final entity = query.findFirst();
      if (entity == null ||
          entity.syncStateCode == SyncState.pendingDelete.code) {
        return null;
      }
      return entity.payloadJson;
    } finally {
      query.close();
    }
  }

  @override
  Future<void> writePayloadJson(String packageId, String payloadJson) async {
    final now = DateTime.now().toUtc();
    final existing = await getByUuid(packageId);
    if (existing != null) {
      existing
        ..payloadJson = payloadJson
        ..updatedAt = now
        ..syncState = existing.rev > 0
            ? SyncState.pendingUpdate
            : SyncState.pendingCreate;
      _box.put(existing);
      return;
    }
    _box.put(
      PackageSettingsEntity(
        uuid: packageId,
        packageId: packageId,
        payloadJson: payloadJson,
        createdAt: now,
        updatedAt: now,
        syncStateCode: SyncState.pendingCreate.code,
      ),
    );
  }

  @override
  Future<void> deletePayload(String packageId) async {
    final existing = await getByUuid(packageId);
    if (existing == null) return;
    if (existing.rev == 0) {
      _box.remove(existing.id);
      return;
    }
    existing
      ..updatedAt = DateTime.now().toUtc()
      ..syncState = SyncState.pendingDelete;
    _box.put(existing);
  }

  @override
  Future<PackageSettingsEntity?> getByUuid(String uuid) async {
    final query = _box
        .query(PackageSettingsEntity_.uuid.equals(uuid))
        .build();
    try {
      return query.findFirst();
    } finally {
      query.close();
    }
  }

  @override
  Future<List<PackageSettingsEntity>> listPending() async {
    final pendingCodes = <int>[
      SyncState.pendingCreate.code,
      SyncState.pendingUpdate.code,
      SyncState.pendingDelete.code,
    ];
    final query = _box
        .query(PackageSettingsEntity_.syncStateCode.oneOf(pendingCodes))
        .order(PackageSettingsEntity_.updatedAt)
        .build();
    try {
      return query.find();
    } finally {
      query.close();
    }
  }

  @override
  Future<void> put(PackageSettingsEntity row) async {
    final existing = await getByUuid(row.uuid);
    if (existing != null && row.id == 0) {
      row.id = existing.id;
    }
    _box.put(row);
  }

  @override
  Future<void> hardDelete(PackageSettingsEntity row) async {
    if (row.id != 0) {
      _box.remove(row.id);
      return;
    }
    final existing = await getByUuid(row.uuid);
    if (existing != null) {
      _box.remove(existing.id);
    }
  }
}
