import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:injectable/injectable.dart';
import 'package:storage/storage.dart';

import '../../domain/entities/activation.dart';
import '../models/activation_dto.dart';

/// Persists signed entitlements snapshots per account in [FlutterSecureStorage]
/// with HMAC integrity + offline grace period and clock-rollback checks.
@LazySingleton()
class ActivationLocalDataSource {
  ActivationLocalDataSource(this._secureStorage);

  final FlutterSecureStorage _secureStorage;

  static const Duration offlineGracePeriod = Duration(days: 7);
  static const String _keyPrefix = 'activation.entitlements.';
  static const String _verifiedAtPrefix = 'activation.verified_at.';
  static const String _redeemedKeyPrefix = 'activation.redeemed_key.';

  // Local integrity key to detect casual tampering of cached payloads.
  // Override per app via --dart-define=FST_LOCAL_SEAL_SECRET=...
  static const String _localSealSecret = String.fromEnvironment(
    'FST_LOCAL_SEAL_SECRET',
    defaultValue: 'fst_entitlements_seal_v1',
  );

  Future<void> save({
    required String userId,
    required EntitlementsResponseDto dto,
    String? deviceId,
    bool isOfflineLicense = false,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final payloadJson = jsonEncode(dto.toJson());
    final boundDeviceId = deviceId ?? '';
    final seal = _computeSeal(
      userId,
      boundDeviceId,
      isOfflineLicense,
      payloadJson,
      nowMs,
    );
    final envelope = jsonEncode(<String, Object?>{
      'user_id': userId,
      'device_id': boundDeviceId,
      'is_offline_license': isOfflineLicense,
      'cached_at_ms': nowMs,
      'payload': payloadJson,
      'seal': seal,
    });
    await _secureStorage.write(key: '$_keyPrefix$userId', value: envelope);
    await _secureStorage.write(
      key: '$_verifiedAtPrefix$userId',
      value: nowMs.toString(),
    );
  }

  /// Reads a locally redeemed offline license (`FST1`/`FST2`) if valid and
  /// bound to [deviceId]. Returns `null` if the cached entry is server-sourced,
  /// expired, tampered, or belongs to a different device.
  Future<EntitlementsSnapshot?> readValidOfflineLicense({
    required String userId,
    String? deviceId,
    DateTime? now,
  }) => _readEnvelope(
    userId: userId,
    deviceId: deviceId,
    now: now,
    ignoreGracePeriod: true,
    requireOfflineLicense: true,
  );

  Future<EntitlementsSnapshot?> readValidCache({
    required String userId,
    String? deviceId,
    DateTime? now,
    bool ignoreGracePeriod = false,
  }) => _readEnvelope(
    userId: userId,
    deviceId: deviceId,
    now: now,
    ignoreGracePeriod: ignoreGracePeriod,
    requireOfflineLicense: false,
  );

  Future<EntitlementsSnapshot?> _readEnvelope({
    required String userId,
    required String? deviceId,
    required DateTime? now,
    required bool ignoreGracePeriod,
    required bool requireOfflineLicense,
  }) async {
    final raw = await _secureStorage.read(key: '$_keyPrefix$userId');
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final cachedUserId = decoded['user_id'] as String?;
      final cachedDeviceId = decoded['device_id'] as String? ?? '';
      final isOfflineLicense = decoded['is_offline_license'] as bool? ?? false;
      final cachedAtMs = decoded['cached_at_ms'] as int?;
      final payloadJson = decoded['payload'] as String?;
      final seal = decoded['seal'] as String?;
      if (cachedUserId != userId ||
          cachedAtMs == null ||
          payloadJson == null ||
          seal == null) {
        return null;
      }

      if (requireOfflineLicense && !isOfflineLicense) {
        return null;
      }

      if (cachedDeviceId.isNotEmpty &&
          deviceId != null &&
          cachedDeviceId != deviceId) {
        return null;
      }

      if (_computeSeal(
            userId,
            cachedDeviceId,
            isOfflineLicense,
            payloadJson,
            cachedAtMs,
          ) !=
          seal) {
        return null;
      }

      final currentNow = (now ?? DateTime.now()).toUtc();
      final cachedAt = DateTime.fromMillisecondsSinceEpoch(
        cachedAtMs,
        isUtc: true,
      );

      // Clock rollback guard: reject if device clock moved before last verify.
      final lastVerifiedRaw = await _secureStorage.read(
        key: '$_verifiedAtPrefix$userId',
      );
      if (lastVerifiedRaw != null) {
        final lastVerifiedMs = int.tryParse(lastVerifiedRaw);
        if (lastVerifiedMs != null &&
            currentNow.millisecondsSinceEpoch + 60000 < lastVerifiedMs) {
          return null;
        }
      }

      final effectiveIgnoreGrace = ignoreGracePeriod || isOfflineLicense;
      if (!effectiveIgnoreGrace &&
          currentNow.difference(cachedAt) > offlineGracePeriod) {
        return null;
      }

      final dtoJson = jsonDecode(payloadJson) as Map<String, dynamic>;
      final dto = EntitlementsResponseDto.fromJson(dtoJson);
      final snapshot = dto.toDomain(
        isOfflineGraceActive: !effectiveIgnoreGrace,
      );

      if (snapshot.expiresAt != null &&
          currentNow.isAfter(snapshot.expiresAt!.toUtc())) {
        return null;
      }

      return snapshot;
    } on Object catch (_) {
      return null;
    }
  }

  Future<void> clear(String userId) async {
    await _secureStorage.delete(key: '$_keyPrefix$userId');
    await _secureStorage.delete(key: '$_verifiedAtPrefix$userId');
  }

  /// Records that [licenseKey] was redeemed by [userId] on this device.
  /// Returns `true` if unclaimed or already claimed by [userId], and `false`
  /// if another account already claimed this key on this device.
  Future<bool> claimOfflineLicenseKey({
    required String userId,
    required String licenseKey,
  }) async {
    final keyHash = sha256.convert(utf8.encode(licenseKey.trim())).toString();
    final storageKey = '$_redeemedKeyPrefix$keyHash';
    final existing = await _secureStorage.read(key: storageKey);
    if (existing != null && existing.isNotEmpty) {
      final parts = existing.split('|');
      if (parts.length == 2) {
        final claimedUserId = parts[0];
        final seal = parts[1];
        if (seal == _computeClaimSeal(keyHash, claimedUserId)) {
          return claimedUserId == userId;
        }
      }
      // Fallback if format was tampered or legacy: reject other accounts.
      return false;
    }

    final seal = _computeClaimSeal(keyHash, userId);
    await _secureStorage.write(key: storageKey, value: '$userId|$seal');
    return true;
  }

  String _computeClaimSeal(String keyHash, String userId) {
    final hmac = Hmac(sha256, utf8.encode(_localSealSecret));
    return hmac.convert(utf8.encode('claim|$keyHash|$userId')).toString();
  }

  String _computeSeal(
    String userId,
    String deviceId,
    bool isOfflineLicense,
    String payloadJson,
    int cachedAtMs,
  ) {
    final hmac = Hmac(sha256, utf8.encode(_localSealSecret));
    return hmac
        .convert(
          utf8.encode(
            '$userId|$deviceId|$isOfflineLicense|$cachedAtMs|$payloadJson',
          ),
        )
        .toString();
  }
}
