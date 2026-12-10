import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../domain/entities/stock_count_session.dart';

part 'stock_sessions_state.freezed.dart';

@freezed
sealed class StockSessionsState with _$StockSessionsState {
  const factory StockSessionsState.initial() = StockSessionsInitial;
  const factory StockSessionsState.loading() = StockSessionsLoading;
  const factory StockSessionsState.loaded({
    required List<StockCountSession> sessions,
    @Default(false) bool isSyncing,
    String? errorMessage,
  }) = StockSessionsLoaded;
  const factory StockSessionsState.failure(String message) =
      StockSessionsFailure;
}
