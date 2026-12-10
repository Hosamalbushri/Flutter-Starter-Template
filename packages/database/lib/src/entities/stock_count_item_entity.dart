import 'package:objectbox/objectbox.dart';

/// ObjectBox row for a counted item inside a stock count session.
@Entity()
class StockCountItemEntity {
  StockCountItemEntity({
    this.id = 0,
    required this.uuid,
    required this.sessionUuid,
    required this.sku,
    required this.barcode,
    required this.name,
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

  @Index()
  String sku;

  @Index()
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

  bool isCounted;
  String notes;

  @Property(type: PropertyType.dateNanoUtc)
  DateTime updatedAt;
}
