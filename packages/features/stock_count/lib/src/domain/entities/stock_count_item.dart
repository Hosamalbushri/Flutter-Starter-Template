import 'package:flutter/foundation.dart';

import 'stock_quantity_breakdown.dart';

/// Variance classification for a stock count line item.
enum StockVarianceKind { uncounted, matched, surplus, shortage }

/// Filter criteria for querying paginated stock count items.
enum StockItemsFilter {
  all,
  matched,
  surplus,
  shortage,
  variance,
  counted,
  uncounted,
  zeroExpected,
  negativeExpected,
}

/// Sort order for querying paginated stock count items.
enum StockItemsSort { nameAsc, updatedDesc, uncountedFirst, varianceDesc }

/// Field scope for filtering item search queries.
enum StockSearchScope { all, name, sku, barcode }

/// Normalizes Arabic-Indic (`٠-٩`) and Eastern Arabic-Indic (`۰-۹`) digits
/// to ASCII (`0-9`) so searches work seamlessly with Arabic keyboards.
String normalizeSearchDigits(String input) {
  if (input.isEmpty) return input;
  final buf = StringBuffer();
  for (final code in input.codeUnits) {
    if (code >= 0x0660 && code <= 0x0669) {
      buf.writeCharCode(0x0030 + (code - 0x0660));
    } else if (code >= 0x06F0 && code <= 0x06F9) {
      buf.writeCharCode(0x0030 + (code - 0x06F0));
    } else {
      buf.writeCharCode(code);
    }
  }
  return buf.toString();
}

/// Canonical normalized key for SKU / barcode lookups (`sessionSkuKey`,
/// `sessionBarcodeKey`) across DB indexes, streaming import, and rapid scan.
String normalizeStockCodeKey(String raw) =>
    normalizeSearchDigits(raw.trim()).toLowerCase();

/// Canonical normalized text for DB-indexed `nameNormalized` search & sorting.
String normalizeStockSearchText(String raw) =>
    normalizeSearchDigits(raw.trim()).toLowerCase();

/// Expands a scanned barcode into ordered lookup candidates (exact code first,
/// followed by EAN-13 / UPC-A equivalents when a 14-digit GTIN-14 has leading zeros).
List<String> expandBarcodeLookupCandidates(String rawCode) {
  final normalized = normalizeSearchDigits(rawCode.trim());
  if (normalized.isEmpty) return const [];
  final candidates = <String>[normalized];
  if (normalized.length == 14 && normalized.startsWith('0')) {
    final ean13 = normalized.substring(1);
    if (ean13.isNotEmpty) candidates.add(ean13);
    if (normalized.startsWith('00')) {
      final upca = normalized.substring(2);
      if (upca.isNotEmpty) candidates.add(upca);
    }
  }
  return candidates;
}

/// Paginated slice of [StockCountItem]s returned from storage.
@immutable
class StockItemsPage {
  const StockItemsPage({
    required this.items,
    required this.totalMatching,
    required this.hasMore,
  });

  final List<StockCountItem> items;
  final int totalMatching;
  final bool hasMore;
}

/// Pure domain entity representing a single SKU/item inside a stock count session.
@immutable
class StockCountItem {
  const StockCountItem({
    required this.id,
    required this.sessionId,
    required this.sku,
    required this.barcode,
    required this.name,
    this.unit = 'pcs',
    this.subUnitFactor = 1,
    this.analyticalUnitFactor = 1,
    this.expectedBreakdown = const StockQuantityBreakdown(),
    this.countedBreakdown = const StockQuantityBreakdown(),
    this.expectedQty = 0,
    this.countedQty = 0,
    this.isCounted = false,
    this.notes = '',
    required this.updatedAt,
  });

  final String id;
  final String sessionId;
  final String sku;
  final String barcode;
  final String name;
  final String unit;
  final int subUnitFactor;
  final int analyticalUnitFactor;
  final StockQuantityBreakdown expectedBreakdown;
  final StockQuantityBreakdown countedBreakdown;
  final double expectedQty;
  final double countedQty;
  final bool isCounted;
  final String notes;
  final DateTime updatedAt;

  /// Whether this item uses a secondary (sub) packaging tier.
  bool get hasSubUnit =>
      subUnitFactor > 1 ||
      expectedBreakdown.sub != 0 ||
      countedBreakdown.sub != 0;

  /// Whether this item uses a tertiary (analytical) packaging tier.
  bool get hasAnalyticalUnit =>
      analyticalUnitFactor > 1 ||
      expectedBreakdown.analytical != 0 ||
      countedBreakdown.analytical != 0;

  /// Canonical matching key (SKU preferred, then barcode, then ID).
  String get matchKey {
    final normalizedSku = sku.trim().toLowerCase();
    if (normalizedSku.isNotEmpty) return 'sku:$normalizedSku';
    final normalizedBarcode = barcode.trim().toLowerCase();
    if (normalizedBarcode.isNotEmpty) return 'bar:$normalizedBarcode';
    return 'id:$id';
  }

  /// Total expected quantity in smallest units.
  int get expectedTotalUnits => expectedBreakdown.toTotalSmallestUnits(
    subFactor: subUnitFactor,
    analyticalFactor: analyticalUnitFactor,
  );

  /// Total counted quantity in smallest units.
  int get countedTotalUnits => countedBreakdown.toTotalSmallestUnits(
    subFactor: subUnitFactor,
    analyticalFactor: analyticalUnitFactor,
  );

  /// Variance in smallest units (`countedTotalUnits - expectedTotalUnits`).
  int get varianceTotalUnits => countedTotalUnits - expectedTotalUnits;

  /// 3-tier breakdown of the variance.
  StockQuantityBreakdown get varianceBreakdown =>
      StockQuantityBreakdown.fromTotalSmallestUnits(
        varianceTotalUnits,
        subFactor: subUnitFactor,
        analyticalFactor: analyticalUnitFactor,
      );

  /// Difference between physical count and book quantity in main-unit equivalent.
  double get variance => countedQty - expectedQty;

  StockVarianceKind get varianceKind {
    if (!isCounted) return StockVarianceKind.uncounted;
    if (varianceTotalUnits == 0 && variance.abs() < 0.0001) {
      return StockVarianceKind.matched;
    }
    return (varianceTotalUnits != 0 ? varianceTotalUnits > 0 : variance > 0)
        ? StockVarianceKind.surplus
        : StockVarianceKind.shortage;
  }

  StockCountItem copyWith({
    String? id,
    String? sessionId,
    String? sku,
    String? barcode,
    String? name,
    String? unit,
    int? subUnitFactor,
    int? analyticalUnitFactor,
    StockQuantityBreakdown? expectedBreakdown,
    StockQuantityBreakdown? countedBreakdown,
    double? expectedQty,
    double? countedQty,
    bool? isCounted,
    String? notes,
    DateTime? updatedAt,
  }) {
    return StockCountItem(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      subUnitFactor: subUnitFactor ?? this.subUnitFactor,
      analyticalUnitFactor: analyticalUnitFactor ?? this.analyticalUnitFactor,
      expectedBreakdown: expectedBreakdown ?? this.expectedBreakdown,
      countedBreakdown: countedBreakdown ?? this.countedBreakdown,
      expectedQty: expectedQty ?? this.expectedQty,
      countedQty: countedQty ?? this.countedQty,
      isCounted: isCounted ?? this.isCounted,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StockCountItem &&
        other.id == id &&
        other.sessionId == sessionId &&
        other.sku == sku &&
        other.barcode == barcode &&
        other.name == name &&
        other.unit == unit &&
        other.subUnitFactor == subUnitFactor &&
        other.analyticalUnitFactor == analyticalUnitFactor &&
        other.expectedBreakdown == expectedBreakdown &&
        other.countedBreakdown == countedBreakdown &&
        other.expectedQty == expectedQty &&
        other.countedQty == countedQty &&
        other.isCounted == isCounted &&
        other.notes == notes &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    sku,
    barcode,
    name,
    unit,
    subUnitFactor,
    analyticalUnitFactor,
    expectedBreakdown,
    countedBreakdown,
    expectedQty,
    countedQty,
    isCounted,
    notes,
    updatedAt,
  );
}

/// Input payload for adding or updating an item's count in a session.
@immutable
class StockCountItemInput {
  const StockCountItemInput({
    required this.sessionId,
    required this.sku,
    required this.barcode,
    required this.name,
    this.unit = 'pcs',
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
  });

  final String sessionId;
  final String sku;
  final String barcode;
  final String name;
  final String unit;
  final int subUnitFactor;
  final int analyticalUnitFactor;
  final int expectedMainQty;
  final int expectedSubQty;
  final int expectedAnalyticalQty;
  final int countedMainQty;
  final int countedSubQty;
  final int countedAnalyticalQty;
  final bool isCounted;
  final String notes;
}
