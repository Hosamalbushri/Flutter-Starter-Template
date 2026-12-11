import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_merge_compare.dart';
import '../../../domain/entities/stock_quantity_breakdown.dart';
import '../../../domain/usecases/compare_stock_sessions.dart';
import '../../../domain/usecases/record_item_count.dart';

enum StockComparisonFilter { all, conflicts, matched, singleSided }

enum ComparisonResolution { acceptA, acceptB, customBreakdown }

sealed class StockComparisonEffect {
  const StockComparisonEffect(this.id);

  final int id;
}

final class StockComparisonResolvedEffect extends StockComparisonEffect {
  const StockComparisonResolvedEffect(super.id);
}

final class StockComparisonErrorEffect extends StockComparisonEffect {
  const StockComparisonErrorEffect(super.id, this.message);

  final String message;
}

sealed class StockComparisonState {
  const StockComparisonState();
}

final class StockComparisonInitial extends StockComparisonState {
  const StockComparisonInitial();
}

final class StockComparisonLoading extends StockComparisonState {
  const StockComparisonLoading();
}

@immutable
final class StockComparisonLoaded extends StockComparisonState {
  const StockComparisonLoaded({
    required this.report,
    this.filter = StockComparisonFilter.all,
    this.query = '',
    this.isResolving = false,
    this.effect,
  });

  final StockComparisonReport report;
  final StockComparisonFilter filter;
  final String query;
  final bool isResolving;
  final StockComparisonEffect? effect;

  List<StockComparisonRow> get filteredRows {
    final q = query.trim().toLowerCase();
    return report.rows
        .where((row) {
          final matchesFilter = switch (filter) {
            StockComparisonFilter.all => true,
            StockComparisonFilter.conflicts =>
              row.status == StockComparisonStatus.conflict,
            StockComparisonFilter.matched =>
              row.status == StockComparisonStatus.matched,
            StockComparisonFilter.singleSided =>
              row.status == StockComparisonStatus.onlyInA ||
                  row.status == StockComparisonStatus.onlyInB,
          };
          if (!matchesFilter) return false;
          if (q.isEmpty) return true;
          return row.name.toLowerCase().contains(q) ||
              row.sku.toLowerCase().contains(q) ||
              row.barcode.toLowerCase().contains(q);
        })
        .toList(growable: false);
  }

  StockComparisonLoaded copyWith({
    StockComparisonReport? report,
    StockComparisonFilter? filter,
    String? query,
    bool? isResolving,
    StockComparisonEffect? effect,
  }) {
    return StockComparisonLoaded(
      report: report ?? this.report,
      filter: filter ?? this.filter,
      query: query ?? this.query,
      isResolving: isResolving ?? this.isResolving,
      effect: effect ?? this.effect,
    );
  }
}

final class StockComparisonFailure extends StockComparisonState {
  const StockComparisonFailure(this.message);

  final String message;
}

@injectable
class StockComparisonCubit extends Cubit<StockComparisonState> {
  StockComparisonCubit(this._compareSessions, this._setItemCountedQty)
    : super(const StockComparisonInitial());

  final CompareStockSessionsUseCase _compareSessions;
  final SetItemCountedQtyUseCase _setItemCountedQty;
  int _effectSeq = 0;

  int _nextEffectId() => ++_effectSeq;

  Future<void> load(String sessionIdA, String sessionIdB) async {
    emit(const StockComparisonLoading());
    final res = await _compareSessions(
      CompareStockSessionsParams(
        sessionIdA: sessionIdA,
        sessionIdB: sessionIdB,
      ),
    );
    switch (res) {
      case Ok(value: final report):
        emit(StockComparisonLoaded(report: report));
      case Err(:final failure):
        emit(StockComparisonFailure(failure.message));
    }
  }

  void setFilter(StockComparisonFilter filter) {
    final current = state;
    if (current is StockComparisonLoaded) {
      emit(current.copyWith(filter: filter));
    }
  }

  void setQuery(String query) {
    final current = state;
    if (current is StockComparisonLoaded) {
      emit(current.copyWith(query: query));
    }
  }

  Future<void> resolveConflict({
    required StockComparisonRow row,
    required ComparisonResolution choice,
    StockQuantityBreakdown? customBreakdown,
    bool updateSessionA = false,
    bool updateSessionB = false,
  }) async {
    final current = state;
    if (current is! StockComparisonLoaded || current.isResolving) return;
    if (row.status != StockComparisonStatus.conflict ||
        row.itemA == null ||
        row.itemB == null) {
      return;
    }

    final report = current.report;
    final targets = <({String itemId, StockQuantityBreakdown breakdown})>[];

    switch (choice) {
      case ComparisonResolution.acceptA:
        if (report.sessionB.isCompleted) {
          emit(
            current.copyWith(
              effect: StockComparisonErrorEffect(
                _nextEffectId(),
                'Session ${report.sessionB.title} is finalized',
              ),
            ),
          );
          return;
        }
        targets.add((
          itemId: row.itemB!.id,
          breakdown: row.itemA!.countedBreakdown,
        ));
      case ComparisonResolution.acceptB:
        if (report.sessionA.isCompleted) {
          emit(
            current.copyWith(
              effect: StockComparisonErrorEffect(
                _nextEffectId(),
                'Session ${report.sessionA.title} is finalized',
              ),
            ),
          );
          return;
        }
        targets.add((
          itemId: row.itemA!.id,
          breakdown: row.itemB!.countedBreakdown,
        ));
      case ComparisonResolution.customBreakdown:
        if (customBreakdown == null) return;
        if (updateSessionA) {
          if (report.sessionA.isCompleted) {
            emit(
              current.copyWith(
                effect: StockComparisonErrorEffect(
                  _nextEffectId(),
                  'Session ${report.sessionA.title} is finalized',
                ),
              ),
            );
            return;
          }
          targets.add((itemId: row.itemA!.id, breakdown: customBreakdown));
        }
        if (updateSessionB) {
          if (report.sessionB.isCompleted) {
            emit(
              current.copyWith(
                effect: StockComparisonErrorEffect(
                  _nextEffectId(),
                  'Session ${report.sessionB.title} is finalized',
                ),
              ),
            );
            return;
          }
          targets.add((itemId: row.itemB!.id, breakdown: customBreakdown));
        }
    }

    if (targets.isEmpty) return;
    emit(current.copyWith(isResolving: true));

    for (final target in targets) {
      final res = await _setItemCountedQty(
        SetItemCountParams(
          itemId: target.itemId,
          mainQty: target.breakdown.main,
          subQty: target.breakdown.sub,
          analyticalQty: target.breakdown.analytical,
        ),
      );
      if (res case Err(:final failure)) {
        final latest = state;
        if (latest is StockComparisonLoaded) {
          emit(
            latest.copyWith(
              isResolving: false,
              effect: StockComparisonErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        }
        return;
      }
    }

    final reloaded = await _compareSessions(
      CompareStockSessionsParams(
        sessionIdA: report.sessionA.id,
        sessionIdB: report.sessionB.id,
      ),
    );
    final latest = state;
    if (latest is! StockComparisonLoaded) return;

    switch (reloaded) {
      case Ok(value: final nextReport):
        emit(
          latest.copyWith(
            report: nextReport,
            isResolving: false,
            effect: StockComparisonResolvedEffect(_nextEffectId()),
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            isResolving: false,
            effect: StockComparisonErrorEffect(
              _nextEffectId(),
              failure.message,
            ),
          ),
        );
    }
  }
}
