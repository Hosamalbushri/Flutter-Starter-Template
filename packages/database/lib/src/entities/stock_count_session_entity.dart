import 'package:objectbox/objectbox.dart' hide SyncState;
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox row for a stock count session.
///
/// Mutable because ObjectBox writes back into instances during property
/// loading. Conversion to/from the domain `StockCountSession` lives in
/// `feature_stock_count`'s data layer.
@Entity()
class StockCountSessionEntity implements Syncable {
  StockCountSessionEntity({
    this.id = 0,
    required this.uuid,
    required this.title,
    required this.warehouseName,
    this.statusCode = 0,
    required this.createdAt,
    required this.updatedAt,
    this.completedAt,
    this.serverUpdatedAt,
    this.syncStateCode = 0,
    this.rev = 0,
  });

  @Id()
  int id;

  @override
  @Unique()
  String uuid;

  String title;
  String warehouseName;

  /// 0 = draft, 1 = inProgress, 2 = completed.
  int statusCode;

  @Property(type: PropertyType.dateNanoUtc)
  DateTime createdAt;

  @override
  @Property(type: PropertyType.dateNanoUtc)
  DateTime updatedAt;

  @Property(type: PropertyType.dateNanoUtc)
  DateTime? completedAt;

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
