import 'package:objectbox/objectbox.dart';

/// Persisted row for streaming session comparison (`500K x 500K`) so the UI
/// can page comparison results without holding all rows in Dart Heap.
@Entity()
class StockComparisonRowEntity {
  StockComparisonRowEntity({
    this.id = 0,
    required this.comparisonKey,
    required this.itemMatchKey,
    required this.sku,
    required this.barcode,
    required this.name,
    this.nameNormalized = '',
    this.expectedTotalUnits = 0,
    this.countedAUnits = 0,
    this.countedBUnits = 0,
    this.diffUnits = 0,
    this.absDiffUnits = 0,
    this.statusCode = 0,
    this.subUnitFactor = 1,
    this.analyticalUnitFactor = 1,
    this.isResolved = false,
  });

  @Id()
  int id;

  /// Composite identifier for the compared pair: `'${sessionAUuid}_$sessionBUuid'`.
  @Index()
  String comparisonKey;

  String itemMatchKey;
  String sku;
  String barcode;
  String name;

  @Index(type: IndexType.value)
  String nameNormalized;

  int expectedTotalUnits;
  int countedAUnits;
  int countedBUnits;
  int diffUnits;

  @Index()
  int absDiffUnits;

  /// 0 = matched, 1 = diff, 2 = onlyA, 3 = onlyB.
  @Index()
  int statusCode;

  int subUnitFactor;
  int analyticalUnitFactor;
  bool isResolved;
}
