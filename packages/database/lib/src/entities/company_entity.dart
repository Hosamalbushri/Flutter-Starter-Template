import 'package:objectbox/objectbox.dart' hide SyncState;
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox row for a company and its serialized currencies.
///
/// Mutable because ObjectBox writes back into instances during property
/// loading. Conversion to/from the domain `Company` lives in
/// `feature_core_settings`'s data layer.
@Entity()
class CompanyEntity implements Syncable {
  /// Creates a [CompanyEntity].
  CompanyEntity({
    required this.uuid,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.id = 0,
    this.code,
    this.currenciesJson = '[]',
    this.isActive = false,
    this.serverUpdatedAt,
    this.syncStateCode = 0,
    this.rev = 0,
  });

  @Id()
  int id;

  @override
  @Unique()
  String uuid;

  String name;
  String? code;
  String currenciesJson;
  bool isActive;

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
