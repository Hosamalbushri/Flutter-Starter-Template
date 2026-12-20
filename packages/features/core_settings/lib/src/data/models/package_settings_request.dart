import 'package:json_annotation/json_annotation.dart';

part 'package_settings_request.g.dart';

/// Request payload for syncing per-package settings to the backend.
@JsonSerializable(includeIfNull: false)
class PackageSettingsRequest {
  /// Creates a [PackageSettingsRequest].
  const PackageSettingsRequest({
    this.id,
    required this.packageId,
    required this.payload,
  });

  /// Deserializes a [PackageSettingsRequest] from JSON.
  factory PackageSettingsRequest.fromJson(Map<String, dynamic> json) =>
      _$PackageSettingsRequestFromJson(json);

  final String? id;
  final String packageId;
  final Map<String, Object?> payload;

  /// Serializes this request to JSON.
  Map<String, dynamic> toJson() => _$PackageSettingsRequestToJson(this);
}
