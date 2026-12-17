import 'package:objectbox/objectbox.dart';

/// Additional packaging or alias barcode mapped to a `StockCountItemEntity`.
///
/// Enables O(1) lookup of carton/pack/GTIN aliases without scanning item rows.
@Entity()
class StockCountBarcodeAliasEntity {
  StockCountBarcodeAliasEntity({
    this.id = 0,
    required this.sessionBarcodeKey,
    required this.sessionUuid,
    required this.itemUuid,
    required this.barcode,
    this.unitLevelCode = 0,
    this.unitFactor = 1,
  });

  @Id()
  int id;

  /// Normalized composite key: `'$sessionUuid|$normalizedBarcode'`.
  @Index()
  String sessionBarcodeKey;

  @Index()
  String sessionUuid;

  String itemUuid;
  String barcode;

  /// 0 = main, 1 = sub, 2 = analytical.
  int unitLevelCode;

  /// Multiplier in the target unit level (minimum 1).
  int unitFactor;
}
