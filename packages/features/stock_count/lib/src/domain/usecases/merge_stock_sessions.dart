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
    final uniqueSessionIds = param.sessionIds.toSet().toList(growable: false);
    if (uniqueSessionIds.length < 2) {
      return const Err(
        ValidationFailure(
          'At least two distinct sessions are required to merge.',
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
      final fetched = await Future.wait(
        uniqueSessionIds.map((sessionId) async {
          final (session, items) = await (
            _repository.getSession(sessionId),
            _repository.listItems(sessionId),
          ).wait;
          if (session == null) {
            throw StateError('Stock count session $sessionId not found.');
          }
          return (session: session, items: items);
        }),
      );

      final grouped =
          <String, List<({String sourceLabel, StockCountItem item})>>{};

      for (final entry in fetched) {
        final sourceLabel = entry.session.title;
        for (final item in entry.items) {
          grouped.putIfAbsent(item.matchKey, () => []).add((
            sourceLabel: sourceLabel,
            item: item,
          ));
        }
      }

      var overlappingCount = 0;
      final prepared = <({
        String sku,
        String barcode,
        String name,
        String unit,
        int subUnitFactor,
        int analyticalUnitFactor,
        int expectedMainQty,
        int expectedSubQty,
        int expectedAnalyticalQty,
        int countedMainQty,
        int countedSubQty,
        int countedAnalyticalQty,
        bool isCounted,
        String notes,
      })>[];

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
            expected = StockQuantityBreakdown.fromTotalSmallestUnits(
              item.expectedTotalUnits,
              subFactor: t.subUnitFactor,
              analyticalFactor: t.analyticalUnitFactor,
            );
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

        prepared.add((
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
        ));
      }

      final created = await _repository.createSession(
        CreateStockSessionInput(
          title: param.title.trim(),
          warehouseName: param.warehouseName.trim(),
        ),
      );

      final inputs = [
        for (final p in prepared)
          StockCountItemInput(
            sessionId: created.id,
            sku: p.sku,
            barcode: p.barcode,
            name: p.name,
            unit: p.unit,
            subUnitFactor: p.subUnitFactor,
            analyticalUnitFactor: p.analyticalUnitFactor,
            expectedMainQty: p.expectedMainQty,
            expectedSubQty: p.expectedSubQty,
            expectedAnalyticalQty: p.expectedAnalyticalQty,
            countedMainQty: p.countedMainQty,
            countedSubQty: p.countedSubQty,
            countedAnalyticalQty: p.countedAnalyticalQty,
            isCounted: p.isCounted,
            notes: p.notes,
          ),
      ];

      if (inputs.isNotEmpty) {
        await _repository.importItems(sessionId: created.id, items: inputs);
      }

      final refreshed = (await _repository.getSession(created.id)) ?? created;
      return StockCountMergeResult(
        mergedSession: refreshed,
        sourceSessionCount: uniqueSessionIds.length,
        totalMergedItems: inputs.length,
        overlappingItemsCount: overlappingCount,
      );
    });
  }
}
