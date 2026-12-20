import 'dart:async';

import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_merge_compare.dart';
import '../../../domain/entities/stock_quantity_breakdown.dart';
import '../../../domain/usecases/compare_stock_sessions.dart';
import '../../../domain/usecases/create_session_from_comparison.dart';
import '../../../domain/usecases/record_item_count.dart';
import '../../services/stock_operation_task_manager.dart';

enum StockComparisonFilter { all, conflicts, matched, singleSided }

enum StockComparisonSort { conflictsFirst, largestDiffDesc, nameAsc }

enum ComparisonResolution { acceptA, acceptB, customBreakdown }

sealed class StockComparisonEffect {
  const StockComparisonEffect(this.id);

  final int id;
}

final class StockComparisonResolvedEffect extends StockComparisonEffect {
  const StockComparisonResolvedEffect(super.id);
}

final class StockComparisonSessionCreatedEffect extends StockComparisonEffect {
  const StockComparisonSessionCreatedEffect(super.id, this.session);

  final StockCountSession session;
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
  const StockComparisonLoading({this.progress});

  final StockOperationProgress? progress;
}

@immutable
final class StockComparisonLoaded extends StockComparisonState {
  const StockComparisonLoaded({
    required this.report,
    this.filter = StockComparisonFilter.all,
    this.sort = StockComparisonSort.conflictsFirst,
    this.query = '',
    this.isResolving = false,
    this.effect,
    List<StockComparisonRow>? filteredRows,
  }) : _cachedFilteredRows = filteredRows;

  static const Object _unset = Object();

  final StockComparisonReport report;
  final StockComparisonFilter filter;
  final StockComparisonSort sort;
  final String query;
  final bool isResolving;
  final StockComparisonEffect? effect;
  final List<StockComparisonRow>? _cachedFilteredRows;

  List<StockComparisonRow> get filteredRows =>
      _cachedFilteredRows ?? _computeFilteredRows(report, filter, sort, query);

  StockComparisonLoaded copyWith({
    StockComparisonReport? report,
    StockComparisonFilter? filter,
    StockComparisonSort? sort,
    String? query,
    bool? isResolving,
    Object? effect = _unset,
  }) {
    final nextReport = report ?? this.report;
    final nextFilter = filter ?? this.filter;
    final nextSort = sort ?? this.sort;
    final nextQuery = query ?? this.query;
    final nextEffect = identical(effect, _unset)
        ? this.effect
        : effect as StockComparisonEffect?;
    final needsRecompute =
        !identical(nextReport, this.report) ||
        nextFilter != this.filter ||
        nextSort != this.sort ||
        nextQuery != this.query;
    final nextFilteredRows = needsRecompute
        ? _computeFilteredRows(nextReport, nextFilter, nextSort, nextQuery)
        : (_cachedFilteredRows ??
              _computeFilteredRows(
                nextReport,
                nextFilter,
                nextSort,
                nextQuery,
              ));
    return StockComparisonLoaded(
      report: nextReport,
      filter: nextFilter,
      sort: nextSort,
      query: nextQuery,
      isResolving: isResolving ?? this.isResolving,
      effect: nextEffect,
      filteredRows: nextFilteredRows,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StockComparisonLoaded &&
        other.report == report &&
        other.filter == filter &&
        other.sort == sort &&
        other.query == query &&
        other.isResolving == isResolving &&
        other.effect == effect &&
        identical(other._cachedFilteredRows, _cachedFilteredRows);
  }

  @override
  int get hashCode => Object.hash(
    report,
    filter,
    sort,
    query,
    isResolving,
    effect,
    identityHashCode(_cachedFilteredRows),
  );
}

List<StockComparisonRow> _computeFilteredRows(
  StockComparisonReport report,
  StockComparisonFilter filter,
  StockComparisonSort sort,
  String query,
) {
  final q = query.trim().toLowerCase();
  final rows = report.rows.where((row) {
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
  }).toList();

  switch (sort) {
    case StockComparisonSort.conflictsFirst:
      break;
    case StockComparisonSort.largestDiffDesc:
      rows.sort(
        (a, b) => b.diffUnits.abs().compareTo(a.diffUnits.abs()),
      );
    case StockComparisonSort.nameAsc:
      final keyed = [
        for (final row in rows) (row: row, key: row.name.toLowerCase()),
      ]..sort((a, b) => a.key.compareTo(b.key));
      return List<StockComparisonRow>.unmodifiable([
        for (final entry in keyed) entry.row,
      ]);
  }
  return List<StockComparisonRow>.unmodifiable(rows);
}

final class StockComparisonFailure extends StockComparisonState {
  const StockComparisonFailure(this.message);

  final String message;
}

@injectable
class StockComparisonCubit extends Cubit<StockComparisonState> {
  StockComparisonCubit(
    this._compareSessions,
    this._setItemCountedQty, [
    this._createSessionFromComparison,
  ]) : super(const StockComparisonInitial());

  final CompareStockSessionsUseCase _compareSessions;
  final SetItemCountedQtyUseCase _setItemCountedQty;
  final CreateSessionFromComparisonUseCase? _createSessionFromComparison;
  int _effectSeq = 0;
  Timer? _searchDebounce;

  int _nextEffectId() => ++_effectSeq;

  Future<void> load(
    String sessionIdA,
    String sessionIdB, {
    bool forceRefresh = false,
  }) async {
    _searchDebounce?.cancel();
    final attached = StockOperationTaskManager.instance.startOrAttachComparison(
      sessionIdA: sessionIdA,
      sessionIdB: sessionIdB,
      useCase: _compareSessions,
      forceRefresh: forceRefresh,
    );

    final task = attached.task;
    final inFlight = attached.inFlightFuture;

    if (inFlight == null && task.report != null) {
      final report = task.report!;
      emit(
        StockComparisonLoaded(
          report: report,
          filteredRows: _computeFilteredRows(
            report,
            StockComparisonFilter.all,
            StockComparisonSort.conflictsFirst,
            '',
          ),
        ),
      );
      return;
    }

    emit(StockComparisonLoading(progress: task.progress));

    void onTaskTick() {
      if (!isClosed && task.isRunning && state is StockComparisonLoading) {
        emit(StockComparisonLoading(progress: task.progress));
      }
    }

    StockOperationTaskManager.instance.addListener(onTaskTick);
    try {
      final res = await inFlight!;
      if (isClosed) return;
      switch (res) {
        case Ok(value: final report):
          emit(
            StockComparisonLoaded(
              report: report,
              filteredRows: _computeFilteredRows(
                report,
                StockComparisonFilter.all,
                StockComparisonSort.conflictsFirst,
                '',
              ),
            ),
          );
        case Err(:final failure):
          emit(StockComparisonFailure(failure.message));
      }
    } finally {
      StockOperationTaskManager.instance.removeListener(onTaskTick);
    }
  }

  void setFilter(StockComparisonFilter filter) {
    final current = state;
    if (current is StockComparisonLoaded && current.filter != filter) {
      emit(current.copyWith(filter: filter, effect: null));
    }
  }

  void setSort(StockComparisonSort sort) {
    final current = state;
    if (current is StockComparisonLoaded && current.sort != sort) {
      emit(current.copyWith(sort: sort, effect: null));
    }
  }

  void setQuery(String query) {
    _searchDebounce?.cancel();
    final current = state;
    if (current is! StockComparisonLoaded) return;
    final normalized = normalizeSearchDigits(query.trim());
    final effectiveQuery = normalized.length >= 2 ? normalized : '';
    if (current.query == effectiveQuery) return;
    if (effectiveQuery.isEmpty) {
      emit(current.copyWith(query: effectiveQuery, effect: null));
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (isClosed) return;
      final latest = state;
      if (latest is! StockComparisonLoaded || latest.query == effectiveQuery) {
        return;
      }
      emit(latest.copyWith(query: effectiveQuery, effect: null));
    });
  }

  void resetFilters() {
    _searchDebounce?.cancel();
    final current = state;
    if (current is! StockComparisonLoaded) return;
    if (current.query.isEmpty &&
        current.filter == StockComparisonFilter.all &&
        current.sort == StockComparisonSort.conflictsFirst) {
      return;
    }
    emit(
      current.copyWith(
        query: '',
        filter: StockComparisonFilter.all,
        sort: StockComparisonSort.conflictsFirst,
        effect: null,
      ),
    );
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
    emit(current.copyWith(isResolving: true, effect: null));

    for (final target in targets) {
      final res = await _setItemCountedQty(
        SetItemCountParams(
          itemId: target.itemId,
          mainQty: target.breakdown.main,
          subQty: target.breakdown.sub,
          analyticalQty: target.breakdown.analytical,
        ),
      );
      if (isClosed) return;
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

    StockOperationTaskManager.instance.clearComparisonTask(
      StockOperationTaskManager.compareKey(
        report.sessionA.id,
        report.sessionB.id,
      ),
    );
    final reloaded = await _compareSessions(
      CompareStockSessionsParams(
        sessionIdA: report.sessionA.id,
        sessionIdB: report.sessionB.id,
      ),
    );
    if (isClosed) return;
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

  /// Saves the resolved comparison report as a brand-new stock count session.
  Future<void> createSessionFromComparison({
    required String title,
    required String warehouseName,
  }) async {
    final current = state;
    final useCase = _createSessionFromComparison;
    if (useCase == null ||
        current is! StockComparisonLoaded ||
        current.isResolving ||
        current.report.conflictCount > 0) {
      return;
    }

    emit(current.copyWith(isResolving: true, effect: null));
    final started = StockOperationTaskManager.instance
        .startCreateSessionFromComparison(
          useCase: useCase,
          report: current.report,
          title: title,
          warehouseName: warehouseName,
        );
    final res = await started.future;
    if (isClosed) return;
    final latest = state;
    if (latest is! StockComparisonLoaded) return;

    switch (res) {
      case Ok(value: final session):
        StockOperationTaskManager.instance.clearSaveTask(started.taskKey);
        emit(
          latest.copyWith(
            isResolving: false,
            effect: StockComparisonSessionCreatedEffect(
              _nextEffectId(),
              session,
            ),
          ),
        );
      case Err(:final failure):
        StockOperationTaskManager.instance.clearSaveTask(started.taskKey);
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

  @override
  Future<void> close() {
    _searchDebounce?.cancel();
    return super.close();
  }
}
