import 'package:freezed_annotation/freezed_annotation.dart';

part 'stock_count_session_request.freezed.dart';
part 'stock_count_session_request.g.dart';

@freezed
abstract class StockCountSessionRequest with _$StockCountSessionRequest {
  const factory StockCountSessionRequest({
    String? id,
    required String title,
    @JsonKey(name: 'warehouse_name') required String warehouseName,
    @JsonKey(name: 'status_code') required int statusCode,
    @JsonKey(name: 'completed_at') DateTime? completedAt,
  }) = _StockCountSessionRequest;

  factory StockCountSessionRequest.fromJson(Map<String, dynamic> json) =>
      _$StockCountSessionRequestFromJson(json);
}
