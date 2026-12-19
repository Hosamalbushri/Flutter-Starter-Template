import 'package:json_annotation/json_annotation.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../domain/entities/activation.dart';

part 'activation_dto.g.dart';

@JsonSerializable()
class QuotaStatusDto {
  const QuotaStatusDto({
    required this.limit,
    required this.used,
  });

  factory QuotaStatusDto.fromJson(Map<String, dynamic> json) =>
      _$QuotaStatusDtoFromJson(json);

  final int limit;
  final int used;

  Map<String, dynamic> toJson() => _$QuotaStatusDtoToJson(this);

  QuotaStatus toDomain() => QuotaStatus(limit: limit, used: used);
}

@JsonSerializable()
class EntitlementsResponseDto {
  const EntitlementsResponseDto({
    required this.plan,
    required this.features,
    required this.quotas,
    this.expiresAt,
    this.issuedAt,
    this.signature,
  });

  factory EntitlementsResponseDto.fromJson(Map<String, dynamic> json) =>
      _$EntitlementsResponseDtoFromJson(json);

  final String plan;
  final List<String> features;
  final Map<String, QuotaStatusDto> quotas;

  @JsonKey(name: 'expires_at')
  final String? expiresAt;

  @JsonKey(name: 'issued_at')
  final String? issuedAt;

  final String? signature;

  Map<String, dynamic> toJson() => _$EntitlementsResponseDtoToJson(this);

  EntitlementsSnapshot toDomain({bool isOfflineGraceActive = false}) {
    final parsedFeatures = <PaidFeature>{
      for (final raw in features) ?PaidFeature.fromId(raw),
    };
    final parsedQuotas = <QuotaKey, QuotaStatus>{};
    for (final entry in quotas.entries) {
      final key = QuotaKey.fromId(entry.key);
      if (key != null) {
        parsedQuotas[key] = entry.value.toDomain();
      }
    }
    return EntitlementsSnapshot(
      plan: SubscriptionPlan.fromId(plan),
      features: parsedFeatures,
      quotas: parsedQuotas,
      expiresAt: expiresAt != null ? DateTime.tryParse(expiresAt!) : null,
      issuedAt: issuedAt != null ? DateTime.tryParse(issuedAt!) : null,
      isOfflineGraceActive: isOfflineGraceActive,
    );
  }
}

@JsonSerializable()
class RedeemLicenseRequestDto {
  const RedeemLicenseRequestDto({required this.licenseKey});

  factory RedeemLicenseRequestDto.fromJson(Map<String, dynamic> json) =>
      _$RedeemLicenseRequestDtoFromJson(json);

  @JsonKey(name: 'license_key')
  final String licenseKey;

  Map<String, dynamic> toJson() => _$RedeemLicenseRequestDtoToJson(this);
}

@JsonSerializable()
class VerifyReceiptRequestDto {
  const VerifyReceiptRequestDto({
    required this.provider,
    required this.receiptToken,
  });

  factory VerifyReceiptRequestDto.fromJson(Map<String, dynamic> json) =>
      _$VerifyReceiptRequestDtoFromJson(json);

  final String provider;

  @JsonKey(name: 'receipt_token')
  final String receiptToken;

  Map<String, dynamic> toJson() => _$VerifyReceiptRequestDtoToJson(this);
}
