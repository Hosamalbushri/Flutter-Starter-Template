import 'package:json_annotation/json_annotation.dart';

part 'company_dto.g.dart';

/// Server DTO for a synchronized company record.
@JsonSerializable()
class CompanyDto {
  /// Creates a [CompanyDto].
  const CompanyDto({
    required this.id,
    required this.name,
    required this.updatedAt,
    required this.rev,
    this.code,
    this.currencies = const <Map<String, Object?>>[],
    this.isActive = false,
    this.createdAt,
    this.deletedAt,
  });

  /// Deserializes a [CompanyDto] from JSON.
  factory CompanyDto.fromJson(Map<String, dynamic> json) =>
      _$CompanyDtoFromJson(json);

  final String id;
  final String name;
  final String? code;
  final List<Map<String, Object?>> currencies;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;

  /// Serializes this DTO to JSON.
  Map<String, dynamic> toJson() => _$CompanyDtoToJson(this);
}
