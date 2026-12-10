import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../entities/stock_count_session.dart';
import '../entities/stock_merge_compare.dart';
import '../entities/stock_quantity_breakdown.dart';
import '../repositories/stock_count_repository.dart';

class MergeStockSessionsParams {
  const MergeStockSessionsParams({
    required this.sessionIds,
    required this.title,
    required this.warehouseName,
  });

  final List<String> sessionIds;
  final String title;
  final String warehouseName;
}

/// Merges two or more stock count sessions additively into a new consolidated
/// session, summing counted quantities in smallest units while preserving the
/// expected (book) quantity without duplication.
@injectable
class MergeStockSessionsUseCase
    extends UseCase<MergeStockSessionsParams, StockCountMergeResult> {
  const MergeStockSessionsUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountMergeResult>> call(
    MergeStockSessionsParams param,
  ) async {
    if (param.sessionIds.length < 2) {
      return const Err(
        ValidationFailure(
          'At least two sessions are required to merge.',
        ),
      );
    }
    if (param.title.trim().isEmpty || param.warehouseName.trim().isEmpty) {
      return const Err(
        ValidationFailure(
          'Merged session title and warehouse are required.',
        ),
      );
    }

    return runGuarded(() async {
      final grouped =
          <String, List<({String sourceLabel, StockCountItem item})>>{};

      for (var sIdx = 0; sIdx < param.sessionIds.length; sIdx++) {
        final sessionId = param.sessionIds[sIdx];
        final session = await _repository.getSession(sessionId);
        final sourceLabel = session?.title ?? 'S${sIdx + 1}';
        final items = await _repository.listItems(sessionId);

        for (final item in items) {
          final key = _itemMatchKey(item);
          grouped.putIfAbsent(key, () => []).add((
            sourceLabel: sourceLabel,
            item: item,
          ));
        }
      }

      final created = await _repository.createSession(
        CreateStockSessionInput(
          title: param.title.trim(),
          warehouseName: param.warehouseName.trim(),
        ),
      );

      var overlappingCount = 0;
      final inputs = <StockCountItemInput>[];

      for (final entries in grouped.values) {
        if (entries.length > 1) {
          overlappingCount++;
        }
        final t = entries.first.item;
        var expected = t.expectedBreakdown;
        var totalSmallest = 0;
        var isCounted = false;
        final auditNotes = <String>[];

        for (final entry in entries) {
          final item = entry.item;
          if (expected.toTotalSmallestUnits(
                    subFactor: t.subUnitFactor,
                    analyticalFactor: t.analyticalUnitFactor,
                  ) ==
                  0 &&
              item.expectedTotalUnits > 0) {
            expected = item.expectedBreakdown;
          }
          if (item.isCounted) {
            isCounted = true;
            totalSmallest += item.countedTotalUnits;
            auditNotes.add(
              '${entry.sourceLabel}: ${item.countedBreakdown.formatCompact()}',
            );
          }
        }

        final mergedCounted = StockQuantityBreakdown.fromTotalSmallestUnits(
          totalSmallest,
          subFactor: t.subUnitFactor,
          analyticalFactor: t.analyticalUnitFactor,
        );

        inputs.add(
          StockCountItemInput(
            sessionId: created.id,
            sku: t.sku,
            barcode: t.barcode,
            name: t.name,
            unit: t.unit,
            subUnitFactor: t.subUnitFactor,
            analyticalUnitFactor: t.analyticalUnitFactor,
            expectedMainQty: expected.main,
            expectedSubQty: expected.sub,
            expectedAnalyticalQty: expected.analytical,
            countedMainQty: mergedCounted.main,
            countedSubQty: mergedCounted.sub,
            countedAnalyticalQty: mergedCounted.analytical,
            isCounted: isCounted,
            notes: auditNotes.isEmpty
                ? ''
                : 'Merged (${auditNotes.join(' + ')})',
          ),
        );
      }

      if (inputs.isNotEmpty) {
        await _repository.importItems(sessionId: created.id, items: inputs);
      }

      final refreshed = (await _repository.getSession(created.id)) ?? created;
      return StockCountMergeResult(
        mergedSession: refreshed,
        sourceSessionCount: param.sessionIds.length,
        totalMergedItems: inputs.length,
        overlappingItemsCount: overlappingCount,
      );
    });
  }

  static String _itemMatchKey(StockCountItem item) {
    final sku = item.sku.trim().toLowerCase();
    if (sku.isNotEmpty) return 'sku:$sku';
    final barcode = item.barcode.trim().toLowerCase();
    if (barcode.isNotEmpty) return 'bar:$barcode';
    return 'id:${item.id}';
  }
}
