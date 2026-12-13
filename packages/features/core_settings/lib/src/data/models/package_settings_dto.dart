import 'package:json_annotation/json_annotation.dart';

part 'package_settings_dto.g.dart';

/// Server DTO for synchronized per-package settings.
@JsonSerializable()
class PackageSettingsDto {
  /// Creates a [PackageSettingsDto].
  const PackageSettingsDto({
    required this.id,
    required this.packageId,
    required this.payload,
    required this.updatedAt,
    required this.rev,
    this.createdAt,
    this.deletedAt,
  });

  /// Deserializes a [PackageSettingsDto] from JSON.
  factory PackageSettingsDto.fromJson(Map<String, dynamic> json) =>
      _$PackageSettingsDtoFromJson(json);

  final String id;
  final String packageId;
  final Map<String, Object?> payload;
  final DateTime? createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;

  /// Serializes this DTO to JSON.
  Map<String, dynamic> toJson() => _$PackageSettingsDtoToJson(this);
}
