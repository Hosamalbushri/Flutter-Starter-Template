import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import 'stock_count_detail_event.dart';

part 'stock_count_detail_state.freezed.dart';

@freezed
sealed class StockCountDetailState with _$StockCountDetailState {
  const factory StockCountDetailState.initial() = StockCountDetailInitial;
  const factory StockCountDetailState.loading() = StockCountDetailLoading;
  const factory StockCountDetailState.loaded({
    required StockCountSession session,
    required List<StockCountItem> items,
    @Default('') String searchQuery,
    @Default(StockCountFilter.all) StockCountFilter filter,
    String? unknownBarcode,
    String? infoMessage,
    String? errorMessage,
  }) = StockCountDetailLoaded;
  const factory StockCountDetailState.failure(String message) =
      StockCountDetailFailure;
}
