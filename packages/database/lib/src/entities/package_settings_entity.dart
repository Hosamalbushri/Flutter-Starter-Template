import 'package:objectbox/objectbox.dart' hide SyncState;
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox row for persisted per-package settings (synchronized via
/// `rev_sync` so user settings survive device/account changes).
@Entity()
class PackageSettingsEntity implements Syncable {
  /// Creates a [PackageSettingsEntity].
  PackageSettingsEntity({
    required this.uuid,
    required this.packageId,
    required this.createdAt,
    required this.updatedAt,
    this.id = 0,
    this.payloadJson = '{}',
    this.serverUpdatedAt,
    this.syncStateCode = 0,
    this.rev = 0,
  });

  @Id()
  int id;

  @override
  @Unique()
  String uuid;

  @Unique()
  String packageId;

  String payloadJson;

  @Property(type: PropertyType.dateNanoUtc)
  DateTime createdAt;

  @override
  @Property(type: PropertyType.dateNanoUtc)
  DateTime updatedAt;

  @Property(type: PropertyType.dateNanoUtc)
  DateTime? serverUpdatedAt;

  @override
  int rev;

  int syncStateCode;

  @override
  @Transient()
  SyncState get syncState => SyncState.fromCode(syncStateCode);

  @override
  set syncState(SyncState value) => syncStateCode = value.code;
}
