import 'package:json_annotation/json_annotation.dart';

part 'company_request.g.dart';

/// Request payload for creating or updating a company on the backend.
@JsonSerializable(includeIfNull: false)
class CompanyRequest {
  /// Creates a [CompanyRequest].
  const CompanyRequest({
    this.id,
    required this.name,
    this.code,
    this.currencies = const <Map<String, Object?>>[],
    this.isActive = false,
  });

  /// Deserializes a [CompanyRequest] from JSON.
  factory CompanyRequest.fromJson(Map<String, dynamic> json) =>
      _$CompanyRequestFromJson(json);

  final String? id;
  final String name;
  final String? code;
  final List<Map<String, Object?>> currencies;
  final bool isActive;

  /// Serializes this request to JSON.
  Map<String, dynamic> toJson() => _$CompanyRequestToJson(this);
}
