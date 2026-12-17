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
      final grouped = <String, _MergeAccumulator>{};

      Future<void> consumeSession(StockCountSession session) async {
        final sourceLabel = session.title;
        if (session.totalItems <= chunkSize) {
          final items = await _repository.listItems(session.id);
          for (final item in items) {
            _accumulateItem(grouped, sourceLabel, item);
          }
          return;
        }
        var offset = 0;
        while (true) {
          final page = await _repository.listItemsPage(
            sessionId: session.id,
            offset: offset,
            limit: chunkSize,
          );
          if (page.items.isEmpty) break;
          for (final item in page.items) {
            _accumulateItem(grouped, sourceLabel, item);
          }
          offset += page.items.length;
          if (!page.hasMore) break;
        }
      }

      for (final session in sessions) {
        await consumeSession(session);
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

      var overlappingCount = 0;
      var totalMerged = 0;
      final batch = <StockCountItemInput>[];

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
        batch.add(
          StockCountItemInput(
            sessionId: created.id,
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
        totalMerged++;
        if (batch.length >= chunkSize) {
          await _repository.importItems(
            sessionId: created.id,
            items: List<StockCountItemInput>.of(batch, growable: false),
          );
          batch.clear();
        }
      }

      if (batch.isNotEmpty) {
        await _repository.importItems(
          sessionId: created.id,
          items: List<StockCountItemInput>.of(batch, growable: false),
        );
        batch.clear();
      }
      grouped.clear();

      final refreshed = (await _repository.getSession(created.id)) ?? created;
      return StockCountMergeResult(
        mergedSession: refreshed,
        sourceSessionCount: uniqueSessionIds.length,
        totalMergedItems: totalMerged,
        overlappingItemsCount: overlappingCount,
      );
    });
  }

  static void _accumulateItem(
    Map<String, _MergeAccumulator> grouped,
    String sourceLabel,
    StockCountItem item,
  ) {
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
      return;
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
