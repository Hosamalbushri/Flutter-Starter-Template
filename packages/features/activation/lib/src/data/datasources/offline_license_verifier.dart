import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../models/activation_dto.dart';

/// Verifies self-contained offline signed license keys (`FST1.<payload>.<sig>`)
/// so apps without a backend (`--no-backend` / `--minimal`) or offline devices
/// can activate paid plans without network access.
@LazySingleton()
class OfflineLicenseVerifier {
  static const String prefix = 'FST1';
  static const String _signingSecret = 'fst_offline_license_v1_secret';

  /// Verifies [rawKey] and returns an [EntitlementsResponseDto] if valid and
  /// unexpired, or `null` otherwise.
  EntitlementsResponseDto? verify(String rawKey, {DateTime? now}) {
    final normalized = rawKey.trim();
    final parts = normalized.split('.');
    if (parts.length != 3 || parts[0] != prefix) return null;

    final payloadB64 = parts[1];
    final sig = parts[2].toLowerCase();
    final expectedSig = _sign('$prefix.$payloadB64');
    if (sig != expectedSig) return null;

    try {
      final padded = base64Url.normalize(payloadB64);
      final jsonStr = utf8.decode(base64Url.decode(padded));
      final map = jsonDecode(jsonStr);
      if (map is! Map<String, dynamic>) return null;

      final plan = SubscriptionPlan.fromId(map['plan'] as String?);
      final expStr = map['exp'] as String?;
      final expiresAt = expStr != null ? DateTime.tryParse(expStr) : null;
      final currentNow = (now ?? DateTime.now()).toUtc();
      if (expiresAt != null && currentNow.isAfter(expiresAt.toUtc())) {
        return null;
      }

      final rawFeatures = map['features'];
      final features = rawFeatures is List
          ? rawFeatures.whereType<String>().toList()
          : _defaultFeaturesForPlan(plan);

      return EntitlementsResponseDto(
        plan: plan.id,
        features: features,
        quotas: _defaultQuotasForPlan(plan),
        expiresAt: expiresAt?.toUtc().toIso8601String(),
        issuedAt: currentNow.toIso8601String(),
      );
    } on Object catch (_) {
      return null;
    }
  }

  /// Generates a valid signed offline license key (for tests and provisioning
  /// tools).
  static String generateKey({
    required SubscriptionPlan plan,
    DateTime? expiresAt,
    List<String>? features,
  }) {
    final payload = <String, Object?>{
      'plan': plan.id,
      if (expiresAt != null) 'exp': expiresAt.toUtc().toIso8601String(),
      'features': ?features,
    };
    final payloadB64 = base64Url
        .encode(utf8.encode(jsonEncode(payload)))
        .replaceAll('=', '');
    final sig = _sign('$prefix.$payloadB64');
    return '$prefix.$payloadB64.$sig';
  }

  static String _sign(String data) {
    final hmac = Hmac(sha256, utf8.encode(_signingSecret));
    return hmac.convert(utf8.encode(data)).toString();
  }

  static List<String> _defaultFeaturesForPlan(SubscriptionPlan plan) =>
      switch (plan) {
        SubscriptionPlan.free => const [],
        SubscriptionPlan.pro => const [
          'unlimited_bookmarks',
          'unlimited_collections',
          'document_export',
          'cloud_sync',
        ],
        SubscriptionPlan.enterprise => const [
          'unlimited_bookmarks',
          'unlimited_collections',
          'document_export',
          'cloud_sync',
          'multi_account',
        ],
      };

  static Map<String, QuotaStatusDto> _defaultQuotasForPlan(
    SubscriptionPlan plan,
  ) => switch (plan) {
    SubscriptionPlan.free => const {
      'bookmarks': QuotaStatusDto(limit: 20, used: 0),
      'collections': QuotaStatusDto(limit: 5, used: 0),
      'documents': QuotaStatusDto(limit: 10, used: 0),
    },
    SubscriptionPlan.pro => const {
      'bookmarks': QuotaStatusDto(limit: -1, used: 0),
      'collections': QuotaStatusDto(limit: -1, used: 0),
      'documents': QuotaStatusDto(limit: 500, used: 0),
    },
    SubscriptionPlan.enterprise => const {
      'bookmarks': QuotaStatusDto(limit: -1, used: 0),
      'collections': QuotaStatusDto(limit: -1, used: 0),
      'documents': QuotaStatusDto(limit: -1, used: 0),
    },
  };
}
