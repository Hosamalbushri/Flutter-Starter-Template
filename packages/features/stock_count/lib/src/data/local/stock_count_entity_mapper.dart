import 'package:database/database.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';

/// Maps ObjectBox entities to/from pure domain entities.
abstract final class StockCountEntityMapper {
  static StockCountSession sessionToDomain(
    StockCountSessionEntity entity, {
    List<StockCountItemEntity> items = const [],
  }) {
    var counted = 0;
    var matched = 0;
    var surplus = 0;
    var shortage = 0;
    for (final item in items) {
      if (item.isCounted) {
        counted++;
        final sf = item.subUnitFactor < 1 ? 1 : item.subUnitFactor;
        final af = item.analyticalUnitFactor < 1
            ? 1
            : item.analyticalUnitFactor;
        final perMain = sf * af;
        final expectedUnits =
            (item.expectedMainQty * perMain) +
            (item.expectedSubQty * af) +
            item.expectedAnalyticalQty;
        final countedUnits =
            (item.countedMainQty * perMain) +
            (item.countedSubQty * af) +
            item.countedAnalyticalQty;
        if (expectedUnits == countedUnits) {
          matched++;
        } else if (countedUnits > expectedUnits) {
          surplus++;
        } else {
          shortage++;
        }
      }
    }
    return StockCountSession(
      id: entity.uuid,
      title: entity.title,
      warehouseName: entity.warehouseName,
      status: StockCountStatus.fromCode(entity.statusCode),
      createdAt: entity.createdAt.toLocal(),
      updatedAt: entity.updatedAt.toLocal(),
      completedAt: entity.completedAt?.toLocal(),
      totalItems: items.length,
      countedItems: counted,
      matchedItems: matched,
      surplusItems: surplus,
      shortageItems: shortage,
      discrepancyItems: surplus + shortage,
    );
  }

  static StockCountItem itemToDomain(StockCountItemEntity entity) {
    final sf = entity.subUnitFactor < 1 ? 1 : entity.subUnitFactor;
    final af = entity.analyticalUnitFactor < 1
        ? 1
        : entity.analyticalUnitFactor;

    final expected = StockQuantityBreakdown(
      main: entity.expectedMainQty,
      sub: entity.expectedSubQty,
      analytical: entity.expectedAnalyticalQty,
    ).normalize(subFactor: sf, analyticalFactor: af);

    final counted = StockQuantityBreakdown(
      main: entity.countedMainQty,
      sub: entity.countedSubQty,
      analytical: entity.countedAnalyticalQty,
    ).normalize(subFactor: sf, analyticalFactor: af);

    return StockCountItem(
      id: entity.uuid,
      sessionId: entity.sessionUuid,
      sku: entity.sku,
      barcode: entity.barcode,
      name: entity.name,
      unit: entity.unit,
      subUnitFactor: sf,
      analyticalUnitFactor: af,
      expectedBreakdown: expected,
      countedBreakdown: counted,
      expectedQty: expected.toMainEquivalent(
        subFactor: sf,
        analyticalFactor: af,
      ),
      countedQty: counted.toMainEquivalent(
        subFactor: sf,
        analyticalFactor: af,
      ),
      isCounted: entity.isCounted,
      notes: entity.notes,
      updatedAt: entity.updatedAt.toLocal(),
    );
  }
}
