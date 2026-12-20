import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../entities/stock_count_session.dart';
import '../entities/stock_merge_compare.dart';
import '../repositories/stock_count_repository.dart';

class CreateSessionFromComparisonParams {
  const CreateSessionFromComparisonParams({
    required this.report,
    required this.title,
    required this.warehouseName,
    this.onProgress,
  });

  final StockComparisonReport report;
  final String title;
  final String warehouseName;
  final void Function(StockOperationProgress progress)? onProgress;
}

/// Persists a resolved [StockComparisonReport] as a brand-new consolidated
/// [StockCountSession] so the user can review, adjust, or export it directly.
@injectable
class CreateSessionFromComparisonUseCase
    extends UseCase<CreateSessionFromComparisonParams, StockCountSession> {
  const CreateSessionFromComparisonUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountSession>> call(
    CreateSessionFromComparisonParams param,
  ) async {
    final title = param.title.trim();
    final warehouse = param.warehouseName.trim();
    if (title.isEmpty || warehouse.isEmpty) {
      return const Err(
        ValidationFailure('Session title and warehouse are required.'),
      );
    }

    return runGuarded(() async {
      final created = await _repository.createSession(
        CreateStockSessionInput(
          title: title,
          warehouseName: warehouse,
        ),
      );

      param.onProgress?.call(
        StockOperationProgress(
          phase: StockOperationPhase.processing,
          processed: 0,
          total: param.report.rows.length,
        ),
      );

      final payload = (
        sessionId: created.id,
        rows: param.report.rows,
      );
      final items = param.report.rows.length > 1000
          ? await compute(_mapComparisonRowsTopLevel, payload)
          : _mapComparisonRowsTopLevel(payload);

      const chunkSize = 2500;
      for (var i = 0; i < items.length; i += chunkSize) {
        final end = (i + chunkSize < items.length)
            ? i + chunkSize
            : items.length;
        await _repository.importItems(
          sessionId: created.id,
          items: items.sublist(i, end),
        );
        param.onProgress?.call(
          StockOperationProgress(
            phase: StockOperationPhase.saving,
            processed: end,
            total: items.length,
          ),
        );
      }

      return (await _repository.getSession(created.id)) ?? created;
    });
  }
}

List<StockCountItemInput> _mapComparisonRowsTopLevel(
  ({String sessionId, List<StockComparisonRow> rows}) input,
) {
  final result = <StockCountItemInput>[];
  for (final row in input.rows) {
    final itemA = row.itemA;
    final itemB = row.itemB;
    final aCounted = itemA != null && itemA.isCounted;
    final bCounted = itemB != null && itemB.isCounted;
    final source = aCounted ? itemA : (bCounted ? itemB : null);
    final isCounted = source != null;

    result.add(
      StockCountItemInput(
        sessionId: input.sessionId,
        sku: row.sku,
        barcode: row.barcode,
        name: row.name,
        unit: row.unit,
        subUnitFactor: row.subUnitFactor,
        analyticalUnitFactor: row.analyticalUnitFactor,
        expectedMainQty: row.expectedBreakdown.main,
        expectedSubQty: row.expectedBreakdown.sub,
        expectedAnalyticalQty: row.expectedBreakdown.analytical,
        countedMainQty: isCounted ? source.countedBreakdown.main : 0,
        countedSubQty: isCounted ? source.countedBreakdown.sub : 0,
        countedAnalyticalQty: isCounted
            ? source.countedBreakdown.analytical
            : 0,
        isCounted: isCounted,
      ),
    );
  }
  return result;
}
