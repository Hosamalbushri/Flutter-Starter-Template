import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

/// Persists a single application-wide installation identifier shared across
/// all authenticated accounts on this app installation.
///
/// The identifier is stored in platform secure storage so it survives normal
/// app restarts, account switches, and individual account sign-outs, while
/// being wiped on iOS reinstall by `KeychainResetOnReinstall`.
abstract interface class InstallationIdStore {
  /// Returns the cached installation ID if already loaded/generated, or `null`.
  String? get cachedId;

  /// Returns the persisted installation ID, generating and persisting a new
  /// UUID v4 if none exists or if the stored value is empty or invalid.
  ///
  /// Concurrent calls share a single in-flight initialization so they always
  /// resolve to the same identifier.
  Future<String> getOrCreate();
}

const _kInstallationIdKey = 'push.installation_id';

final _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  caseSensitive: false,
);

@LazySingleton(as: InstallationIdStore)
class SecureInstallationIdStore implements InstallationIdStore {
  SecureInstallationIdStore(this._storage) : _random = Random.secure();

  @visibleForTesting
  SecureInstallationIdStore.withRandom(this._storage, this._random);

  final FlutterSecureStorage _storage;
  final Random _random;

  String? _cachedId;
  Future<String>? _pending;

  @override
  String? get cachedId => _cachedId;

  @override
  Future<String> getOrCreate() async {
    final cached = _cachedId;
    if (cached != null) return cached;

    final inflight = _pending ??= _resolveOrCreate();
    try {
      return await inflight;
    } finally {
      if (identical(_pending, inflight)) {
        _pending = null;
      }
    }
  }

  Future<String> _resolveOrCreate() async {
    final stored = await _storage.read(key: _kInstallationIdKey);
    if (stored != null && _isValidUuidV4(stored)) {
      final normalized = stored.trim().toLowerCase();
      _cachedId = normalized;
      return normalized;
    }

    final generated = _generateUuidV4();
    await _storage.write(key: _kInstallationIdKey, value: generated);
    _cachedId = generated;
    return generated;
  }

  bool _isValidUuidV4(String value) => _uuidV4Regex.hasMatch(value.trim());

  String _generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    // Set version to 4 (0100xxxx) and variant to RFC 4122 (10xxxxxx).
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex = [
      for (final b in bytes) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }
}
