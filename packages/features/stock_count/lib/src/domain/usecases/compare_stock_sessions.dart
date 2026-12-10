import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../entities/stock_merge_compare.dart';
import '../repositories/stock_count_repository.dart';

class CompareStockSessionsParams {
  const CompareStockSessionsParams({
    required this.sessionIdA,
    required this.sessionIdB,
  });

  final String sessionIdA;
  final String sessionIdB;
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
      final sessionA = await _repository.getSession(param.sessionIdA);
      final sessionB = await _repository.getSession(param.sessionIdB);
      if (sessionA == null || sessionB == null) {
        throw StateError('One or both stock count sessions were not found.');
      }

      final itemsA = await _repository.listItems(param.sessionIdA);
      final itemsB = await _repository.listItems(param.sessionIdB);

      final mapA = <String, StockCountItem>{
        for (final item in itemsA) _matchKey(item): item,
      };
      final mapB = <String, StockCountItem>{
        for (final item in itemsB) _matchKey(item): item,
      };

      final allKeys = <String>{...mapA.keys, ...mapB.keys};
      final rows = <StockComparisonRow>[];
      var exactMatchCount = 0;
      var conflictCount = 0;
      var onlyInACount = 0;
      var onlyInBCount = 0;

      for (final key in allKeys) {
        final a = mapA[key];
        final b = mapB[key];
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
            expectedBreakdown: a != null && a.expectedTotalUnits > 0
                ? a.expectedBreakdown
                : ref.expectedBreakdown,
            itemA: a,
            itemB: b,
            diffUnits: diffUnits,
            status: status,
          ),
        );
      }

      // Conflicts first, then single-sided, then matched, then uncounted.
      rows.sort((x, y) {
        final orderCompare = _statusPriority(
          x.status,
        ).compareTo(_statusPriority(y.status));
        if (orderCompare != 0) return orderCompare;
        return x.name.compareTo(y.name);
      });

      return StockComparisonReport(
        sessionA: sessionA,
        sessionB: sessionB,
        rows: rows,
        exactMatchCount: exactMatchCount,
        conflictCount: conflictCount,
        onlyInACount: onlyInACount,
        onlyInBCount: onlyInBCount,
      );
    });
  }

  static int _statusPriority(StockComparisonStatus status) => switch (status) {
    StockComparisonStatus.conflict => 0,
    StockComparisonStatus.onlyInA => 1,
    StockComparisonStatus.onlyInB => 2,
    StockComparisonStatus.matched => 3,
    StockComparisonStatus.bothUncounted => 4,
  };

  static String _matchKey(StockCountItem item) {
    final sku = item.sku.trim().toLowerCase();
    if (sku.isNotEmpty) return 'sku:$sku';
    final barcode = item.barcode.trim().toLowerCase();
    if (barcode.isNotEmpty) return 'bar:$barcode';
    return 'id:${item.id}';
  }
}
