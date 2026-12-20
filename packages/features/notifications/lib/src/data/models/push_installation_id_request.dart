import 'package:json_annotation/json_annotation.dart';

part 'push_installation_id_request.g.dart';

@JsonSerializable()
class PushInstallationIdRequest {
  const PushInstallationIdRequest({required this.installationId});

  factory PushInstallationIdRequest.fromJson(Map<String, dynamic> json) =>
      _$PushInstallationIdRequestFromJson(json);

  @JsonKey(name: 'installation_id')
  final String installationId;

  Map<String, dynamic> toJson() => _$PushInstallationIdRequestToJson(this);
}
