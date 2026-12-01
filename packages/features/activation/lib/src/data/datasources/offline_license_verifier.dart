import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' hide Hmac;
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../models/activation_dto.dart';
import 'device_fingerprint_service.dart';

/// Verifies self-contained offline signed license keys:
/// - `FST2.<payload>.<ed25519Sig>`: Asymmetric Ed25519 signature + optional
///   single-device binding (`did`). Only the embedded public key ships in the
///   app; the private key stays with the issuer.
/// - `FST1.<payload>.<hmacSig>`: Legacy HMAC-SHA256 format.
@LazySingleton()
class OfflineLicenseVerifier {
  OfflineLicenseVerifier() : this.withPublicKey(defaultPublicKeyBase64);

  OfflineLicenseVerifier.withPublicKey(String publicKeyBase64)
    : _publicKeyBytes = base64Url.decode(
        base64Url.normalize(publicKeyBase64),
      );

  static const String prefix = 'FST1';
  static const String prefixV2 = 'FST2';

  /// Ed25519 public key used to verify `FST2` license keys.
  /// Can be overridden at build time via `--dart-define=FST_LICENSE_PUBLIC_KEY=...`.
  static const String defaultPublicKeyBase64 = String.fromEnvironment(
    'FST_LICENSE_PUBLIC_KEY',
    defaultValue: 'LLiy8XHUsLvs1m-7Q7dlFP71nzrTRDXyocIVOg2RepE',
  );

  static const String _signingSecret = 'fst_offline_license_v1_secret';

  final List<int> _publicKeyBytes;

  /// Verifies [rawKey] against its cryptographic signature, expiration, and
  /// optional [currentDeviceId] binding. Returns `null` if invalid.
  Future<EntitlementsResponseDto?> verify(
    String rawKey, {
    String? currentDeviceId,
    DateTime? now,
  }) async {
    final normalized = rawKey.trim();
    final parts = normalized.split('.');
    if (parts.length != 3) return null;

    final version = parts[0];
    final payloadB64 = parts[1];
    final sigPart = parts[2];

    if (version == prefixV2) {
      final verified = await _verifyEd25519(
        message: '$prefixV2.$payloadB64',
        signatureB64: sigPart,
      );
      if (!verified) return null;
      return _decodePayload(
        payloadB64,
        currentDeviceId: currentDeviceId,
        now: now,
      );
    }

    // Legacy FST1 uses a symmetric HMAC secret; disable in release builds so
    // only asymmetric Ed25519 (FST2) keys are accepted in production.
    if (!kReleaseMode && version == prefix) {
      final expectedSig = _signHmac('$prefix.$payloadB64');
      if (sigPart.toLowerCase() != expectedSig) return null;
      return _decodePayload(
        payloadB64,
        currentDeviceId: currentDeviceId,
        now: now,
      );
    }

    return null;
  }

  Future<bool> _verifyEd25519({
    required String message,
    required String signatureB64,
  }) async {
    try {
      final sigBytes = base64Url.decode(base64Url.normalize(signatureB64));
      final algorithm = Ed25519();
      final publicKey = SimplePublicKey(
        _publicKeyBytes,
        type: KeyPairType.ed25519,
      );
      return await algorithm.verify(
        utf8.encode(message),
        signature: Signature(sigBytes, publicKey: publicKey),
      );
    } on Object catch (_) {
      return false;
    }
  }

  EntitlementsResponseDto? _decodePayload(
    String payloadB64, {
    required String? currentDeviceId,
    required DateTime? now,
  }) {
    try {
      final padded = base64Url.normalize(payloadB64);
      final jsonStr = utf8.decode(base64Url.decode(padded));
      final map = jsonDecode(jsonStr);
      if (map is! Map<String, dynamic>) return null;

      // Enforce single-device binding when `did` is embedded in the license.
      final boundDeviceId = map['did'] as String?;
      if (boundDeviceId != null && boundDeviceId.trim().isNotEmpty) {
        if (currentDeviceId == null || currentDeviceId.trim().isEmpty) {
          return null;
        }
        final expectedDid = DeviceFingerprintService.normalizeDeviceId(
          boundDeviceId,
        );
        final actualDid = DeviceFingerprintService.normalizeDeviceId(
          currentDeviceId,
        );
        if (expectedDid != actualDid) return null;
      }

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

  /// Generates a legacy `FST1` HMAC-signed license key (primarily for unit tests).
  static String generateKey({
    required SubscriptionPlan plan,
    String? deviceId,
    DateTime? expiresAt,
    List<String>? features,
  }) {
    final payload = <String, Object?>{
      'plan': plan.id,
      if (deviceId != null && deviceId.trim().isNotEmpty)
        'did': DeviceFingerprintService.normalizeDeviceId(deviceId),
      if (expiresAt != null) 'exp': expiresAt.toUtc().toIso8601String(),
      'features': ?features,
    };
    final payloadB64 = base64Url
        .encode(utf8.encode(jsonEncode(payload)))
        .replaceAll('=', '');
    final sig = _signHmac('$prefix.$payloadB64');
    return '$prefix.$payloadB64.$sig';
  }

  /// Generates an asymmetric Ed25519-signed `FST2` license key bound to
  /// [deviceId] (when provided).
  static Future<String> generateKeyV2({
    required SubscriptionPlan plan,
    required String privateKeyBase64,
    String? deviceId,
    DateTime? expiresAt,
    List<String>? features,
  }) async {
    final payload = <String, Object?>{
      'plan': plan.id,
      if (deviceId != null && deviceId.trim().isNotEmpty)
        'did': DeviceFingerprintService.normalizeDeviceId(deviceId),
      if (expiresAt != null) 'exp': expiresAt.toUtc().toIso8601String(),
      'features': ?features,
    };
    final payloadB64 = base64Url
        .encode(utf8.encode(jsonEncode(payload)))
        .replaceAll('=', '');
    final message = '$prefixV2.$payloadB64';

    final algorithm = Ed25519();
    final seed = base64Url.decode(base64Url.normalize(privateKeyBase64));
    final keyPair = await algorithm.newKeyPairFromSeed(seed);
    final signature = await algorithm.sign(
      utf8.encode(message),
      keyPair: keyPair,
    );
    final sigB64 = base64Url.encode(signature.bytes).replaceAll('=', '');
    return '$message.$sigB64';
  }

  static String _signHmac(String data) {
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
