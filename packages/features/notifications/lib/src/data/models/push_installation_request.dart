import 'package:json_annotation/json_annotation.dart';

part 'push_installation_request.g.dart';

@JsonSerializable(includeIfNull: true)
class PushInstallationRequest {
  const PushInstallationRequest({
    required this.installationId,
    required this.fcmToken,
    required this.platform,
  });

  factory PushInstallationRequest.fromJson(Map<String, dynamic> json) =>
      _$PushInstallationRequestFromJson(json);

  @JsonKey(name: 'installation_id')
  final String installationId;

  @JsonKey(name: 'fcm_token', includeIfNull: true)
  final String? fcmToken;

  @JsonKey(name: 'platform')
  final String platform;

  Map<String, dynamic> toJson() => _$PushInstallationRequestToJson(this);
}
