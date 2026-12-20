import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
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
    this.onProgress,
  });

  final List<String> sessionIds;
  final String title;
  final String warehouseName;
  final void Function(StockOperationProgress progress)? onProgress;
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
      param.onProgress?.call(
        const StockOperationProgress(phase: StockOperationPhase.reading),
      );

      final sessions = await Future.wait(
        uniqueSessionIds.map((sessionId) async {
          final session = await _repository.getSession(sessionId);
          if (session == null) {
            throw StateError('Stock count session $sessionId not found.');
          }
          return session;
        }),
      );

      const chunkSize = 2500;
      final estimatedTotal = sessions.fold<int>(
        0,
        (sum, s) => sum + s.totalItems,
      );
      var readCount = 0;
      final sessionBatches =
          <({String sourceLabel, List<StockCountItem> items})>[];

      for (final session in sessions) {
        if (session.totalItems <= chunkSize) {
          final items = await _repository.listItems(session.id);
          readCount += items.length;
          sessionBatches.add((sourceLabel: session.title, items: items));
          param.onProgress?.call(
            StockOperationProgress(
              phase: StockOperationPhase.reading,
              processed: readCount,
              total: estimatedTotal,
            ),
          );
          continue;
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
        sessionBatches.add((sourceLabel: session.title, items: collected));
      }

      final hasBlind = sessions.any((s) => s.isBlindCount);
      final inheritedPinHash = hasBlind
          ? sessions.map((s) => s.lockPinHash).whereType<String>().firstOrNull
          : null;

      final created = await _repository.createSession(
        CreateStockSessionInput(
          title: param.title.trim(),
          warehouseName: param.warehouseName.trim(),
          isBlindCount: hasBlind,
          lockPinHash: inheritedPinHash,
        ),
      );

      param.onProgress?.call(
        StockOperationProgress(
          phase: StockOperationPhase.processing,
          processed: 0,
          total: readCount,
        ),
      );

      final payload = (sessionId: created.id, batches: sessionBatches);
      final prepared = readCount > 1000
          ? await compute(_prepareMergeTopLevel, payload)
          : _prepareMergeTopLevel(payload);

      final totalMerged = prepared.items.length;
      for (var i = 0; i < totalMerged; i += chunkSize) {
        final end = (i + chunkSize < totalMerged) ? i + chunkSize : totalMerged;
        await _repository.importItems(
          sessionId: created.id,
          items: prepared.items.sublist(i, end),
        );
        param.onProgress?.call(
          StockOperationProgress(
            phase: StockOperationPhase.saving,
            processed: end,
            total: totalMerged,
          ),
        );
      }

      final refreshed = (await _repository.getSession(created.id)) ?? created;
      return StockCountMergeResult(
        mergedSession: refreshed,
        sourceSessionCount: uniqueSessionIds.length,
        totalMergedItems: totalMerged,
        overlappingItemsCount: prepared.overlappingCount,
      );
    });
  }
}

typedef _MergePreparedResult = ({
  List<StockCountItemInput> items,
  int overlappingCount,
});

_MergePreparedResult _prepareMergeTopLevel(
  ({
    String sessionId,
    List<({String sourceLabel, List<StockCountItem> items})> batches,
  })
  input,
) {
  final grouped = <String, _MergeAccumulator>{};

  for (final batch in input.batches) {
    final sourceLabel = batch.sourceLabel;
    for (final item in batch.items) {
      final existing = grouped[item.matchKey];
      if (existing == null) {
        grouped[item.matchKey] = _MergeAccumulator(
          sku: item.sku,
          barcode: item.barcode,
          name: item.name,
          unit: item.unit,
          subUnitFactor: item.subUnitFactor,
          analyticalUnitFactor: item.analyticalUnitFactor,
          expectedTotalUnits: item.expectedTotalUnits,
          countedTotalUnits: item.isCounted ? item.countedTotalUnits : 0,
          isCounted: item.isCounted,
          notes: item.isCounted
              ? '$sourceLabel: ${item.countedBreakdown.formatCompact()}'
              : '',
        );
        continue;
      }
      existing.entryCount++;
      if (existing.expectedTotalUnits == 0 && item.expectedTotalUnits != 0) {
        existing.expectedTotalUnits = item.expectedTotalUnits;
      }
      if (item.isCounted) {
        existing.isCounted = true;
        existing.countedTotalUnits += item.countedTotalUnits;
        if (existing.notes.isNotEmpty) {
          existing.notes.write(' + ');
        }
        existing.notes.write(
          '$sourceLabel: ${item.countedBreakdown.formatCompact()}',
        );
      }
    }
  }

  var overlappingCount = 0;
  final items = <StockCountItemInput>[];
  for (final acc in grouped.values) {
    if (acc.entryCount > 1) {
      overlappingCount++;
    }
    final expected = StockQuantityBreakdown.fromTotalSmallestUnits(
      acc.expectedTotalUnits,
      subFactor: acc.subUnitFactor,
      analyticalFactor: acc.analyticalUnitFactor,
    );
    final mergedCounted = StockQuantityBreakdown.fromTotalSmallestUnits(
      acc.countedTotalUnits,
      subFactor: acc.subUnitFactor,
      analyticalFactor: acc.analyticalUnitFactor,
    );
    items.add(
      StockCountItemInput(
        sessionId: input.sessionId,
        sku: acc.sku,
        barcode: acc.barcode,
        name: acc.name,
        unit: acc.unit,
        subUnitFactor: acc.subUnitFactor,
        analyticalUnitFactor: acc.analyticalUnitFactor,
        expectedMainQty: expected.main,
        expectedSubQty: expected.sub,
        expectedAnalyticalQty: expected.analytical,
        countedMainQty: mergedCounted.main,
        countedSubQty: mergedCounted.sub,
        countedAnalyticalQty: mergedCounted.analytical,
        isCounted: acc.isCounted,
        notes: acc.notes.isEmpty ? '' : 'Merged (${acc.notes})',
      ),
    );
  }
  grouped.clear();

  return (items: items, overlappingCount: overlappingCount);
}

final class _MergeAccumulator {
  _MergeAccumulator({
    required this.sku,
    required this.barcode,
    required this.name,
    required this.unit,
    required this.subUnitFactor,
    required this.analyticalUnitFactor,
    required this.expectedTotalUnits,
    required this.countedTotalUnits,
    required this.isCounted,
    required String notes,
  }) : notes = StringBuffer(notes);

  final String sku;
  final String barcode;
  final String name;
  final String unit;
  final int subUnitFactor;
  final int analyticalUnitFactor;
  int expectedTotalUnits;
  int countedTotalUnits;
  bool isCounted;
  int entryCount = 1;
  final StringBuffer notes;
}
