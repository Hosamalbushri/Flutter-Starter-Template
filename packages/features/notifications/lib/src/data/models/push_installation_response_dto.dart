import 'package:json_annotation/json_annotation.dart';

part 'push_installation_response_dto.g.dart';

@JsonSerializable()
class PushInstallationResponseDto {
  const PushInstallationResponseDto({
    required this.installationId,
    required this.platform,
    required this.isActive,
  });

  factory PushInstallationResponseDto.fromJson(Map<String, dynamic> json) =>
      _$PushInstallationResponseDtoFromJson(json);

  @JsonKey(name: 'installation_id')
  final String installationId;

  @JsonKey(name: 'platform')
  final String platform;

  @JsonKey(name: 'is_active')
  final bool isActive;

  Map<String, dynamic> toJson() => _$PushInstallationResponseDtoToJson(this);
}
