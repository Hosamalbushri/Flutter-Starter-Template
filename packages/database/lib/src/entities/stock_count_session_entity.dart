import 'package:objectbox/objectbox.dart' hide SyncState;
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox row for a stock count session.
///
/// Includes materialized O(1) KPI counters so opening sessions or listing
/// sessions never requires loading 500K+ child items into memory.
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
    this.totalItemsCount = 0,
    this.countedItemsCount = 0,
    this.matchedItemsCount = 0,
    this.surplusItemsCount = 0,
    this.shortageItemsCount = 0,
    this.zeroExpectedItemsCount = 0,
    this.negativeExpectedItemsCount = 0,
    this.countersVersion = 2,
    this.isBlindCount = false,
    this.lockPinHash,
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

  int totalItemsCount;
  int countedItemsCount;
  int matchedItemsCount;
  int surplusItemsCount;
  int shortageItemsCount;
  int zeroExpectedItemsCount;
  int negativeExpectedItemsCount;

  /// 0/1 = legacy un-backfilled session, 2 = materialized counters & item keys.
  int countersVersion;

  /// Whether expected book quantities & variances are hidden from the counter.
  bool isBlindCount;

  /// Optional hashed supervisor PIN required to unlock blind mode locally.
  String? lockPinHash;

  @override
  @Transient()
  SyncState get syncState => SyncState.fromCode(syncStateCode);

  @override
  set syncState(SyncState value) => syncStateCode = value.code;
}
