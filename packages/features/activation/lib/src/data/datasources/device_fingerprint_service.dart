import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:storage/storage.dart';

/// Produces a stable, per-device identifier (`DEV-XXXX-XXXX-XXXX-XXXX`)
/// persisted in [FlutterSecureStorage] so offline license keys can be bound
/// to a single device.
@LazySingleton()
class DeviceFingerprintService {
  DeviceFingerprintService(this._secureStorage)
    : _deviceInfo = DeviceInfoPlugin();

  final FlutterSecureStorage _secureStorage;
  final DeviceInfoPlugin _deviceInfo;

  static const String _storageKey = 'activation.device_fingerprint_v1';
  static const String _appSalt = String.fromEnvironment(
    'FST_DEVICE_SALT',
    defaultValue: 'fst_device_v1',
  );

  String? _cachedRawId;

  /// Normalizes a formatted (`DEV-XXXX-...`) or raw device ID into a
  /// canonical 16-character uppercase hex string.
  static String normalizeDeviceId(String input) {
    var cleaned = input.trim().toUpperCase();
    if (cleaned.startsWith('DEV-')) {
      cleaned = cleaned.substring(4);
    }
    return cleaned.replaceAll('-', '').replaceAll(' ', '');
  }

  /// Formats a raw 16-character device ID as `DEV-XXXX-XXXX-XXXX-XXXX`.
  static String formatDeviceCode(String rawId) {
    final normalized = normalizeDeviceId(rawId);
    if (normalized.length < 16) return 'DEV-$normalized';
    final groups = <String>[
      for (var i = 0; i < 16; i += 4) normalized.substring(i, i + 4),
    ];
    return 'DEV-${groups.join('-')}';
  }

  /// Returns the canonical 16-character uppercase device identifier.
  Future<String> getRawDeviceId() async {
    final cached = _cachedRawId;
    if (cached != null && cached.isNotEmpty) return cached;

    try {
      final stored = await _secureStorage.read(key: _storageKey);
      if (stored != null && stored.isNotEmpty) {
        final normalized = normalizeDeviceId(stored);
        _cachedRawId = normalized;
        return normalized;
      }
    } on Object catch (_) {
      // Fall through to hardware/random derivation if secure storage is
      // unavailable in a test environment.
    }

    final hardwareSeed = await _readPlatformSeed();
    final digest = sha256
        .convert(utf8.encode('$_appSalt:$hardwareSeed'))
        .toString()
        .substring(0, 16)
        .toUpperCase();

    _cachedRawId = digest;
    try {
      await _secureStorage.write(key: _storageKey, value: digest);
    } on Object catch (_) {
      // Ignore write failures in headless test environments.
    }
    return digest;
  }

  /// Returns the user-facing formatted device code (`DEV-XXXX-XXXX-XXXX-XXXX`).
  Future<String> getFormattedDeviceCode() async =>
      formatDeviceCode(await getRawDeviceId());

  Future<String> _readPlatformSeed() async {
    try {
      if (kIsWeb) {
        final webInfo = await _deviceInfo.webBrowserInfo;
        return 'web:${webInfo.userAgent ?? ''}:${webInfo.platform ?? ''}:${_randomHex()}';
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final android = await _deviceInfo.androidInfo;
          return 'android:${android.id}:${android.fingerprint}:${android.model}:${android.hardware}';
        case TargetPlatform.iOS:
          final ios = await _deviceInfo.iosInfo;
          return 'ios:${ios.identifierForVendor ?? _randomHex()}';
        case TargetPlatform.macOS:
          final mac = await _deviceInfo.macOsInfo;
          return 'macos:${mac.systemGUID ?? _randomHex()}';
        case TargetPlatform.windows:
          final win = await _deviceInfo.windowsInfo;
          return 'windows:${win.deviceId}';
        case TargetPlatform.linux:
          final linux = await _deviceInfo.linuxInfo;
          return 'linux:${linux.machineId ?? _randomHex()}';
        case TargetPlatform.fuchsia:
          return 'fuchsia:${_randomHex()}';
      }
    } on Object catch (_) {
      return 'fallback:${_randomHex()}';
    }
  }

  static String _randomHex() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
