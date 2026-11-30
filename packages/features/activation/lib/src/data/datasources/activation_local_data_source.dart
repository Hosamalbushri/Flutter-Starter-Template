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

  // Local integrity key to detect casual tampering of cached payloads.
  // Authoritative enforcement always happens on the backend.
  static const String _localSealSecret = 'fst_entitlements_seal_v1';

  Future<void> save({
    required String userId,
    required EntitlementsResponseDto dto,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final payloadJson = jsonEncode(dto.toJson());
    final seal = _computeSeal(userId, payloadJson, nowMs);
    final envelope = jsonEncode(<String, Object?>{
      'user_id': userId,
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

  Future<EntitlementsSnapshot?> readValidCache({
    required String userId,
    DateTime? now,
    bool ignoreGracePeriod = false,
  }) async {
    final raw = await _secureStorage.read(key: '$_keyPrefix$userId');
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final cachedUserId = decoded['user_id'] as String?;
      final cachedAtMs = decoded['cached_at_ms'] as int?;
      final payloadJson = decoded['payload'] as String?;
      final seal = decoded['seal'] as String?;
      if (cachedUserId != userId ||
          cachedAtMs == null ||
          payloadJson == null ||
          seal == null) {
        return null;
      }

      if (_computeSeal(userId, payloadJson, cachedAtMs) != seal) {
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

      if (!ignoreGracePeriod &&
          currentNow.difference(cachedAt) > offlineGracePeriod) {
        return null;
      }

      final dtoJson = jsonDecode(payloadJson) as Map<String, dynamic>;
      final dto = EntitlementsResponseDto.fromJson(dtoJson);
      final snapshot = dto.toDomain(
        isOfflineGraceActive: !ignoreGracePeriod,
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

  String _computeSeal(String userId, String payloadJson, int cachedAtMs) {
    final hmac = Hmac(sha256, utf8.encode(_localSealSecret));
    return hmac
        .convert(utf8.encode('$userId|$cachedAtMs|$payloadJson'))
        .toString();
  }
}
