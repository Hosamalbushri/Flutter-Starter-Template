import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';

/// Persists monotonic/monthly usage counters in [FlutterSecureStorage] with
/// HMAC-SHA256 integrity sealing and clock-rollback protection so cumulative
/// quotas (e.g. `documents` exports) survive app restarts and resist tampering.
@LazySingleton()
class SealedUsageStore {
  SealedUsageStore(this._secureStorage);

  final FlutterSecureStorage _secureStorage;

  static const String _keyPrefix = 'activation.usage.';
  static const Duration _clockSkewTolerance = Duration(minutes: 1);

  static const String _sealSecret = String.fromEnvironment(
    'FST_LOCAL_SEAL_SECRET',
    defaultValue: 'fst_entitlements_seal_v1',
  );

  Future<Map<String, int>> readCounts({
    required String userId,
    String deviceId = '',
    DateTime? now,
  }) async {
    final raw = await _secureStorage.read(key: '$_keyPrefix$userId');
    if (raw == null || raw.isEmpty) return const {};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const {};

      final storedUser = decoded['user_id'] as String?;
      final storedDevice = decoded['device_id'] as String? ?? '';
      final updatedAtMs = decoded['updated_at_ms'] as int?;
      final countsJson = decoded['counts'] as String?;
      final seal = decoded['seal'] as String?;
      if (storedUser != userId ||
          updatedAtMs == null ||
          countsJson == null ||
          seal == null) {
        return const {};
      }
      if (storedDevice.isNotEmpty &&
          deviceId.isNotEmpty &&
          storedDevice != deviceId) {
        return const {};
      }
      final expectedSeal = _computeSeal(
        userId: userId,
        deviceId: storedDevice,
        updatedAtMs: updatedAtMs,
        countsJson: countsJson,
      );
      if (expectedSeal != seal) {
        return const {};
      }

      final countsMap = jsonDecode(countsJson);
      if (countsMap is! Map<String, dynamic>) return const {};

      final currentNow = (now ?? DateTime.now()).toUtc();
      final lastUpdated = DateTime.fromMillisecondsSinceEpoch(
        updatedAtMs,
        isUtc: true,
      );
      final isClockRollback =
          currentNow.millisecondsSinceEpoch +
              _clockSkewTolerance.inMilliseconds <
          updatedAtMs;

      final result = <String, int>{};
      for (final entry in countsMap.entries) {
        final rawVal = entry.value;
        if (rawVal is! num || rawVal < 0) continue;
        final mode = defaultQuotaMeteringMode(entry.key);
        if (mode == QuotaMeteringMode.monthly &&
            !isClockRollback &&
            (currentNow.year != lastUpdated.year ||
                currentNow.month != lastUpdated.month)) {
          continue;
        }
        result[entry.key] = rawVal.toInt();
      }
      return result;
    } on Object {
      return const {};
    }
  }

  Future<void> saveCounts({
    required String userId,
    required Map<String, int> counts,
    String deviceId = '',
    DateTime? now,
  }) async {
    final sanitized = <String, int>{
      for (final entry in counts.entries)
        if (entry.value > 0) entry.key: entry.value,
    };
    final nowMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final countsJson = jsonEncode(sanitized);
    final seal = _computeSeal(
      userId: userId,
      deviceId: deviceId,
      updatedAtMs: nowMs,
      countsJson: countsJson,
    );
    final envelope = jsonEncode(<String, Object?>{
      'user_id': userId,
      'device_id': deviceId,
      'updated_at_ms': nowMs,
      'counts': countsJson,
      'seal': seal,
    });
    await _secureStorage.write(key: '$_keyPrefix$userId', value: envelope);
  }

  Future<void> clear(String userId) =>
      _secureStorage.delete(key: '$_keyPrefix$userId');

  String _computeSeal({
    required String userId,
    required String deviceId,
    required int updatedAtMs,
    required String countsJson,
  }) {
    final mac = Hmac(sha256, utf8.encode(_sealSecret));
    return mac
        .convert(utf8.encode('$userId|$deviceId|$updatedAtMs|$countsJson'))
        .toString();
  }
}
