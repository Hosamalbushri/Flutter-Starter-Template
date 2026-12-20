import 'package:flutter/foundation.dart';

import 'stock_count_item.dart';
import 'stock_count_session.dart';
import 'stock_quantity_breakdown.dart';

/// Stage of a long-running stock merge or comparison operation.
enum StockOperationPhase { reading, processing, saving }

/// Progress snapshot emitted during large session merge or comparison.
@immutable
class StockOperationProgress {
  const StockOperationProgress({
    required this.phase,
    this.processed = 0,
    this.total = 0,
  });

  final StockOperationPhase phase;
  final int processed;
  final int total;

  double? get fraction =>
      total > 0 ? (processed / total).clamp(0.0, 1.0) : null;
}

/// Result returned by merging two or more stock count sessions additively.
@immutable
class StockCountMergeResult {
  const StockCountMergeResult({
    required this.mergedSession,
    required this.sourceSessionCount,
    required this.totalMergedItems,
    required this.overlappingItemsCount,
  });

  final StockCountSession mergedSession;
  final int sourceSessionCount;
  final int totalMergedItems;
  final int overlappingItemsCount;
}

/// Classification of an item when comparing two blind stock count sessions.
enum StockComparisonStatus {
  matched,
  conflict,
  onlyInA,
  onlyInB,
  bothUncounted,
}

/// Single SKU row in a side-by-side comparison between two sessions.
@immutable
class StockComparisonRow {
  const StockComparisonRow({
    required this.sku,
    required this.barcode,
    required this.name,
    required this.unit,
    required this.subUnitFactor,
    required this.analyticalUnitFactor,
    required this.expectedBreakdown,
    required this.itemA,
    required this.itemB,
    required this.diffUnits,
    required this.status,
  });

  final String sku;
  final String barcode;
  final String name;
  final String unit;
  final int subUnitFactor;
  final int analyticalUnitFactor;
  final StockQuantityBreakdown expectedBreakdown;
  final StockCountItem? itemA;
  final StockCountItem? itemB;

  /// `countedA_smallest - countedB_smallest`.
  final int diffUnits;
  final StockComparisonStatus status;

  StockQuantityBreakdown get diffBreakdown =>
      StockQuantityBreakdown.fromTotalSmallestUnits(
        diffUnits,
        subFactor: subUnitFactor,
        analyticalFactor: analyticalUnitFactor,
      );
}

/// Full comparison report between two stock count sessions.
@immutable
class StockComparisonReport {
  const StockComparisonReport({
    required this.sessionA,
    required this.sessionB,
    required this.rows,
    required this.exactMatchCount,
    required this.conflictCount,
    required this.onlyInACount,
    required this.onlyInBCount,
  });

  final StockCountSession sessionA;
  final StockCountSession sessionB;
  final List<StockComparisonRow> rows;
  final int exactMatchCount;
  final int conflictCount;
  final int onlyInACount;
  final int onlyInBCount;

  int get totalUniqueItems => rows.length;
}
