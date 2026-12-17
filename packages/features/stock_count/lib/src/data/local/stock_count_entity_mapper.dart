import 'package:database/database.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';

/// Maps ObjectBox entities to/from pure domain entities and maintains
/// overflow-safe materialized index & KPI fields.
abstract final class StockCountEntityMapper {
  /// Maximum allowed conversion factor per tier to prevent `int64` overflow.
  static const int maxPackagingFactor = 10000;

  /// Maximum absolute quantity per tier (`2^28`, ~268M) so
  /// `qty * maxFactor * maxFactor` never overflows signed 64-bit integers.
  static const int maxTierQty = 1 << 28;

  /// Builds the composite indexed key `'$sessionUuid|$normalizedCode'`.
  static String buildSessionCodeKey(String sessionUuid, String rawCode) {
    final normalized = normalizeStockCodeKey(rawCode);
    if (normalized.isEmpty) return '';
    return '$sessionUuid|$normalized';
  }

  /// Populates all computed/indexed fields on [entity] with overflow guards.
  static void populateComputedFields(StockCountItemEntity entity) {
    final sf = entity.subUnitFactor.clamp(1, maxPackagingFactor);
    final af = entity.analyticalUnitFactor.clamp(1, maxPackagingFactor);
    final perMain = sf * af;

    final expMain = entity.expectedMainQty.clamp(-maxTierQty, maxTierQty);
    final expSub = entity.expectedSubQty.clamp(-maxTierQty, maxTierQty);
    final expAna = entity.expectedAnalyticalQty.clamp(-maxTierQty, maxTierQty);

    final cntMain = entity.countedMainQty.clamp(0, maxTierQty);
    final cntSub = entity.countedSubQty.clamp(0, maxTierQty);
    final cntAna = entity.countedAnalyticalQty.clamp(0, maxTierQty);

    final expectedUnits = (expMain * perMain) + (expSub * af) + expAna;
    final countedUnits = (cntMain * perMain) + (cntSub * af) + cntAna;
    final varianceUnits = countedUnits - expectedUnits;

    final varianceKindCode = !entity.isCounted
        ? 0
        : (varianceUnits == 0 ? 1 : (varianceUnits > 0 ? 2 : 3));

    entity
      ..subUnitFactor = sf
      ..analyticalUnitFactor = af
      ..expectedMainQty = expMain
      ..expectedSubQty = expSub
      ..expectedAnalyticalQty = expAna
      ..countedMainQty = cntMain
      ..countedSubQty = cntSub
      ..countedAnalyticalQty = cntAna
      ..sessionSkuKey = buildSessionCodeKey(entity.sessionUuid, entity.sku)
      ..sessionBarcodeKey = buildSessionCodeKey(
        entity.sessionUuid,
        entity.barcode,
      )
      ..nameNormalized = normalizeStockSearchText(entity.name)
      ..expectedTotalUnits = expectedUnits
      ..absVarianceUnits = entity.isCounted ? varianceUnits.abs() : 0
      ..varianceKindCode = varianceKindCode;
  }

  static StockCountSession sessionToDomain(
    StockCountSessionEntity entity, {
    List<StockCountItemEntity> items = const [],
  }) {
    // O(1) fast path when session counters are materialized (v2) and caller
    // did not supply an explicit item list.
    if (items.isEmpty && entity.countersVersion >= 2) {
      final total = entity.totalItemsCount < 0 ? 0 : entity.totalItemsCount;
      final counted = entity.countedItemsCount.clamp(0, total);
      final matched = entity.matchedItemsCount.clamp(0, total);
      final surplus = entity.surplusItemsCount.clamp(0, total);
      final shortage = entity.shortageItemsCount.clamp(0, total);
      final zeroExp = entity.zeroExpectedItemsCount.clamp(0, total);
      final negExp = entity.negativeExpectedItemsCount.clamp(0, total);
      return StockCountSession(
        id: entity.uuid,
        title: entity.title,
        warehouseName: entity.warehouseName,
        status: StockCountStatus.fromCode(entity.statusCode),
        createdAt: entity.createdAt.toLocal(),
        updatedAt: entity.updatedAt.toLocal(),
        completedAt: entity.completedAt?.toLocal(),
        totalItems: total,
        countedItems: counted,
        matchedItems: matched,
        surplusItems: surplus,
        shortageItems: shortage,
        discrepancyItems: surplus + shortage,
        zeroExpectedItems: zeroExp,
        negativeExpectedItems: negExp,
        isBlindCount: entity.isBlindCount,
        lockPinHash: entity.lockPinHash,
      );
    }

    var counted = 0;
    var matched = 0;
    var surplus = 0;
    var shortage = 0;
    var zeroExp = 0;
    var negExp = 0;
    for (final item in items) {
      final sf = item.subUnitFactor.clamp(1, maxPackagingFactor);
      final af = item.analyticalUnitFactor.clamp(1, maxPackagingFactor);
      final perMain = sf * af;
      final expectedUnits =
          (item.expectedMainQty * perMain) +
          (item.expectedSubQty * af) +
          item.expectedAnalyticalQty;
      if (expectedUnits == 0) {
        zeroExp++;
      } else if (expectedUnits < 0) {
        negExp++;
      }
      if (item.isCounted) {
        counted++;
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
      zeroExpectedItems: zeroExp,
      negativeExpectedItems: negExp,
      isBlindCount: entity.isBlindCount,
      lockPinHash: entity.lockPinHash,
    );
  }

  static StockCountItem itemToDomain(StockCountItemEntity entity) {
    final sf = entity.subUnitFactor.clamp(1, maxPackagingFactor);
    final af = entity.analyticalUnitFactor.clamp(1, maxPackagingFactor);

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
