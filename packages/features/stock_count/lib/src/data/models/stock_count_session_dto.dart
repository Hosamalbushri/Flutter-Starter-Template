import 'package:freezed_annotation/freezed_annotation.dart';

part 'stock_count_session_dto.freezed.dart';
part 'stock_count_session_dto.g.dart';

@freezed
abstract class StockCountSessionDto with _$StockCountSessionDto {
  const factory StockCountSessionDto({
    required String id,
    required String title,
    @JsonKey(name: 'warehouse_name') required String warehouseName,
    @JsonKey(name: 'status_code') @Default(0) int statusCode,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    @JsonKey(name: 'updated_at') required DateTime updatedAt,
    @JsonKey(name: 'completed_at') DateTime? completedAt,
    @Default(0) int rev,
    @JsonKey(name: 'deleted_at') DateTime? deletedAt,
  }) = _StockCountSessionDto;

  factory StockCountSessionDto.fromJson(Map<String, dynamic> json) =>
      _$StockCountSessionDtoFromJson(json);
}
