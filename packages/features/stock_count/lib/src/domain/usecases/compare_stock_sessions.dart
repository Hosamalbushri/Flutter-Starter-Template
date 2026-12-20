import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../entities/stock_count_session.dart';
import '../entities/stock_merge_compare.dart';
import '../repositories/stock_count_repository.dart';

class CompareStockSessionsParams {
  const CompareStockSessionsParams({
    required this.sessionIdA,
    required this.sessionIdB,
    this.onProgress,
  });

  final String sessionIdA;
  final String sessionIdB;
  final void Function(StockOperationProgress progress)? onProgress;
}

/// Compares two independent (blind double-count) stock count sessions
/// side-by-side and surfaces conflicts, single-sided items, and matches.
@injectable
class CompareStockSessionsUseCase
    extends UseCase<CompareStockSessionsParams, StockComparisonReport> {
  const CompareStockSessionsUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockComparisonReport>> call(
    CompareStockSessionsParams param,
  ) async {
    if (param.sessionIdA == param.sessionIdB) {
      return const Err(
        ValidationFailure(
          'Please select two different sessions to compare.',
        ),
      );
    }

    return runGuarded(() async {
      param.onProgress?.call(
        const StockOperationProgress(phase: StockOperationPhase.reading),
      );

      final (sessionA, sessionB) = await (
        _repository.getSession(param.sessionIdA),
        _repository.getSession(param.sessionIdB),
      ).wait;
      if (sessionA == null || sessionB == null) {
        throw StateError('One or both stock count sessions were not found.');
      }
      if (sessionA.isBlindCount || sessionB.isBlindCount) {
        throw StateError(
          'Blind stock count sessions cannot be compared on this device.',
        );
      }

      const chunkSize = 2500;
      final estimatedTotal = sessionA.totalItems + sessionB.totalItems;
      final useStreaming =
          sessionA.totalItems > chunkSize || sessionB.totalItems > chunkSize;
      var readCount = 0;

      Future<List<StockCountItem>> loadItems(StockCountSession session) async {
        if (!useStreaming) {
          final items = await _repository.listItems(session.id);
          readCount += items.length;
          param.onProgress?.call(
            StockOperationProgress(
              phase: StockOperationPhase.reading,
              processed: readCount,
              total: estimatedTotal,
            ),
          );
          return items;
        }
        final collected = <StockCountItem>[];
        var offset = 0;
        while (true) {
          final page = await _repository.listItemsPage(
            sessionId: session.id,
            offset: offset,
            limit: chunkSize,
          );
          if (page.items.isEmpty) break;
          collected.addAll(page.items);
          offset += page.items.length;
          readCount += page.items.length;
          param.onProgress?.call(
            StockOperationProgress(
              phase: StockOperationPhase.reading,
              processed: readCount,
              total: estimatedTotal,
            ),
          );
          if (!page.hasMore) break;
          await Future<void>.delayed(Duration.zero);
        }
        return collected;
      }

      final (itemsA, itemsB) = await (
        loadItems(sessionA),
        loadItems(sessionB),
      ).wait;

      final totalItems = itemsA.length + itemsB.length;
      param.onProgress?.call(
        StockOperationProgress(
          phase: StockOperationPhase.processing,
          processed: 0,
          total: totalItems,
        ),
      );

      final payload = (itemsA: itemsA, itemsB: itemsB);
      final computed = totalItems > 1000
          ? await compute(_buildComparisonTopLevel, payload)
          : _buildComparisonTopLevel(payload);

      return StockComparisonReport(
        sessionA: sessionA,
        sessionB: sessionB,
        rows: computed.rows,
        exactMatchCount: computed.exactMatchCount,
        conflictCount: computed.conflictCount,
        onlyInACount: computed.onlyInACount,
        onlyInBCount: computed.onlyInBCount,
      );
    });
  }
}

typedef _CompareComputedResult = ({
  List<StockComparisonRow> rows,
  int exactMatchCount,
  int conflictCount,
  int onlyInACount,
  int onlyInBCount,
});

_CompareComputedResult _buildComparisonTopLevel(
  ({List<StockCountItem> itemsA, List<StockCountItem> itemsB}) input,
) {
  final mapA = <String, StockCountItem>{
    for (final item in input.itemsA) item.matchKey: item,
  };
  final mapB = <String, StockCountItem>{
    for (final item in input.itemsB) item.matchKey: item,
  };

  final rows = <StockComparisonRow>[];
  var exactMatchCount = 0;
  var conflictCount = 0;
  var onlyInACount = 0;
  var onlyInBCount = 0;

  void addRow(StockCountItem? a, StockCountItem? b) {
    final ref = a ?? b!;
    final aCounted = a != null && a.isCounted;
    final bCounted = b != null && b.isCounted;
    final aUnits = aCounted ? a.countedTotalUnits : 0;
    final bUnits = bCounted ? b.countedTotalUnits : 0;
    final diffUnits = aUnits - bUnits;

    final StockComparisonStatus status;
    if (a != null && b == null) {
      status = StockComparisonStatus.onlyInA;
      onlyInACount++;
    } else if (a == null && b != null) {
      status = StockComparisonStatus.onlyInB;
      onlyInBCount++;
    } else if (!aCounted && !bCounted) {
      status = StockComparisonStatus.bothUncounted;
    } else if (aCounted && !bCounted) {
      status = StockComparisonStatus.onlyInA;
      onlyInACount++;
    } else if (!aCounted && bCounted) {
      status = StockComparisonStatus.onlyInB;
      onlyInBCount++;
    } else if (diffUnits == 0) {
      status = StockComparisonStatus.matched;
      exactMatchCount++;
    } else {
      status = StockComparisonStatus.conflict;
      conflictCount++;
    }

    rows.add(
      StockComparisonRow(
        sku: ref.sku,
        barcode: ref.barcode,
        name: ref.name,
        unit: ref.unit,
        subUnitFactor: ref.subUnitFactor,
        analyticalUnitFactor: ref.analyticalUnitFactor,
        expectedBreakdown: a != null && a.expectedTotalUnits != 0
            ? a.expectedBreakdown
            : ref.expectedBreakdown,
        itemA: a,
        itemB: b,
        diffUnits: diffUnits,
        status: status,
      ),
    );
  }

  for (final entry in mapB.entries) {
    final a = mapA.remove(entry.key);
    addRow(a, entry.value);
  }
  for (final a in mapA.values) {
    addRow(a, null);
  }
  mapA.clear();
  mapB.clear();

  // Conflicts first, then single-sided, then matched, then uncounted.
  final keyedRows =
      [
        for (final row in rows)
          (
            row: row,
            priority: _comparisonStatusPriority(row.status),
            nameKey: row.name.toLowerCase(),
          ),
      ]..sort((x, y) {
        final orderCompare = x.priority.compareTo(y.priority);
        if (orderCompare != 0) return orderCompare;
        return x.nameKey.compareTo(y.nameKey);
      });
  final sortedRows = [for (final entry in keyedRows) entry.row];

  return (
    rows: sortedRows,
    exactMatchCount: exactMatchCount,
    conflictCount: conflictCount,
    onlyInACount: onlyInACount,
    onlyInBCount: onlyInBCount,
  );
}

int _comparisonStatusPriority(StockComparisonStatus status) => switch (status) {
  StockComparisonStatus.conflict => 0,
  StockComparisonStatus.onlyInA => 1,
  StockComparisonStatus.onlyInB => 2,
  StockComparisonStatus.matched => 3,
  StockComparisonStatus.bothUncounted => 4,
};
