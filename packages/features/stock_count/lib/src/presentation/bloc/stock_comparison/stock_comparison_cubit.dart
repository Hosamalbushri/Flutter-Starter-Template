import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_merge_compare.dart';
import '../../../domain/usecases/compare_stock_sessions.dart';

enum StockComparisonFilter { all, conflicts, matched, singleSided }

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
  });

  final StockComparisonReport report;
  final StockComparisonFilter filter;
  final String query;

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
  }) {
    return StockComparisonLoaded(
      report: report ?? this.report,
      filter: filter ?? this.filter,
      query: query ?? this.query,
    );
  }
}

final class StockComparisonFailure extends StockComparisonState {
  const StockComparisonFailure(this.message);

  final String message;
}

@injectable
class StockComparisonCubit extends Cubit<StockComparisonState> {
  StockComparisonCubit(this._compareSessions)
    : super(const StockComparisonInitial());

  final CompareStockSessionsUseCase _compareSessions;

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
}
