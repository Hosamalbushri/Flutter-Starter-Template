import 'package:objectbox/objectbox.dart';

/// ObjectBox row for a counted item inside a stock count session.
///
/// Indexed specifically for 500K+ scale operations:
/// - [sessionSkuKey] & [sessionBarcodeKey]: O(1) single-field lookup per session
/// - [nameNormalized]: `IndexType.value` for fast prefix/substring search & sort
/// - [expectedTotalUnits]: O(log N) range queries (`== 0`, `< 0`, `> 0`)
/// - [absVarianceUnits]: O(log N) `varianceDesc` sorting in DB
/// - [varianceKindCode]: O(log N) filter tab counting & paging
/// - [importBatchId]: chunked rollback of interrupted imports
@Entity()
class StockCountItemEntity {
  StockCountItemEntity({
    this.id = 0,
    required this.uuid,
    required this.sessionUuid,
    required this.sku,
    required this.barcode,
    required this.name,
    this.sessionSkuKey = '',
    this.sessionBarcodeKey = '',
    this.nameNormalized = '',
    this.unit = 'pcs',
    this.expectedQty = 0,
    this.countedQty = 0,
    this.subUnitFactor = 1,
    this.analyticalUnitFactor = 1,
    this.expectedMainQty = 0,
    this.expectedSubQty = 0,
    this.expectedAnalyticalQty = 0,
    this.countedMainQty = 0,
    this.countedSubQty = 0,
    this.countedAnalyticalQty = 0,
    this.expectedTotalUnits = 0,
    this.absVarianceUnits = 0,
    this.varianceKindCode = 0,
    this.importBatchId = '',
    this.isCounted = false,
    this.notes = '',
    required this.updatedAt,
  });

  @Id()
  int id;

  @Unique()
  String uuid;

  @Index()
  String sessionUuid;

  /// Normalized composite key: `'$sessionUuid|$normalizedSku'`.
  @Index()
  String sessionSkuKey;

  /// Normalized composite key: `'$sessionUuid|$normalizedBarcode'`.
  @Index()
  String sessionBarcodeKey;

  /// Lowercased/normalized name for fast DB-level search & ordering.
  @Index(type: IndexType.value)
  String nameNormalized;

  String sku;
  String barcode;
  String name;
  String unit;
  double expectedQty;
  double countedQty;

  /// Number of sub-units per 1 main unit (minimum 1).
  int subUnitFactor;

  /// Number of analytical units per 1 sub-unit (minimum 1).
  int analyticalUnitFactor;

  int expectedMainQty;
  int expectedSubQty;
  int expectedAnalyticalQty;

  int countedMainQty;
  int countedSubQty;
  int countedAnalyticalQty;

  /// Signed total expected quantity in smallest units (supports negative/zero).
  @Index()
  int expectedTotalUnits;

  /// Absolute variance in smallest units for O(log N) DB sorting.
  @Index()
  int absVarianceUnits;

  /// 0 = uncounted, 1 = matched, 2 = surplus, 3 = shortage.
  @Index()
  int varianceKindCode;

  /// Batch identifier for atomic/chunked import rollback.
  @Index()
  String importBatchId;

  @Index()
  bool isCounted;
  String notes;

  @Index()
  @Property(type: PropertyType.dateNanoUtc)
  DateTime updatedAt;
}
