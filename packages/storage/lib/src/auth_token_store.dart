import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

/// Persists authentication tokens (access + refresh) in platform-encrypted
/// storage, scoped per account when [activeAccountId] is set.
/// This is the source of truth the network transport reads from.
abstract interface class AuthTokenStore {
  String? get activeAccountId;
  String? get accessToken;
  String? get refreshToken;

  String? accessTokenFor(String accountId);
  String? refreshTokenFor(String accountId);

  /// Loads persisted tokens into the in-memory cache. Idempotent.
  Future<void> load();

  /// Switches which account's tokens [accessToken] and [refreshToken] expose.
  Future<void> setActiveAccount(String? accountId);

  /// Persists tokens for a specific [accountId] and updates the active cache
  /// if [accountId] is currently active.
  Future<void> saveAccountTokens({
    required String accountId,
    required String accessToken,
    required String refreshToken,
  });

  /// Updates tokens for the currently active account (or legacy un-scoped slot
  /// when [activeAccountId] is null).
  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  });

  /// Clears tokens for the currently active account (not the persisted user).
  Future<void> clearTokens();

  /// Clears tokens for a specific [accountId].
  Future<void> clearAccountTokens(String accountId);
}

const _kAccessKey = 'auth.access_token';
const _kRefreshKey = 'auth.refresh_token';
const _kActiveAccountKey = 'auth.active_account_id';
const _kAccessPrefix = 'auth.access_token.';
const _kRefreshPrefix = 'auth.refresh_token.';

@LazySingleton(as: AuthTokenStore)
class SecureAuthTokenStore implements AuthTokenStore {
  SecureAuthTokenStore(this._storage);

  final FlutterSecureStorage _storage;

  String? _activeAccountId;
  String? _legacyAccessToken;
  String? _legacyRefreshToken;
  final Map<String, String> _accessTokens = {};
  final Map<String, String> _refreshTokens = {};
  bool _loaded = false;
  Future<void>? _loadFuture;

  @override
  String? get activeAccountId => _activeAccountId;

  @override
  String? get accessToken {
    final id = _activeAccountId;
    return id != null ? _accessTokens[id] : _legacyAccessToken;
  }

  @override
  String? get refreshToken {
    final id = _activeAccountId;
    return id != null ? _refreshTokens[id] : _legacyRefreshToken;
  }

  @override
  String? accessTokenFor(String accountId) => _accessTokens[accountId];

  @override
  String? refreshTokenFor(String accountId) => _refreshTokens[accountId];

  @override
  Future<void> load() => _loadFuture ??= _loadImpl();

  Future<void> _loadImpl() async {
    if (_loaded) return;
    final values = await _storage.readAll();
    _activeAccountId = values[_kActiveAccountKey];
    _legacyAccessToken = values[_kAccessKey];
    _legacyRefreshToken = values[_kRefreshKey];
    for (final entry in values.entries) {
      if (entry.key.startsWith(_kAccessPrefix)) {
        final id = entry.key.substring(_kAccessPrefix.length);
        if (id.isNotEmpty) _accessTokens[id] = entry.value;
      } else if (entry.key.startsWith(_kRefreshPrefix)) {
        final id = entry.key.substring(_kRefreshPrefix.length);
        if (id.isNotEmpty) _refreshTokens[id] = entry.value;
      }
    }
    _loaded = true;
  }

  @override
  Future<void> setActiveAccount(String? accountId) async {
    await _loadFuture;
    _activeAccountId = accountId;
    _loaded = true;
    if (accountId == null) {
      await _storage.delete(key: _kActiveAccountKey);
    } else {
      await _storage.write(key: _kActiveAccountKey, value: accountId);
    }
  }

  @override
  Future<void> saveAccountTokens({
    required String accountId,
    required String accessToken,
    required String refreshToken,
  }) async {
    await _loadFuture;
    _accessTokens[accountId] = accessToken;
    _refreshTokens[accountId] = refreshToken;
    _loaded = true;
    await Future.wait([
      _storage.write(key: '$_kAccessPrefix$accountId', value: accessToken),
      _storage.write(key: '$_kRefreshPrefix$accountId', value: refreshToken),
    ]);
  }

  @override
  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    // Wait out an in-flight load first, so its late snapshot can't clobber the
    // fresh tokens we're about to set.
    await _loadFuture;
    final id = _activeAccountId;
    if (id != null) {
      await saveAccountTokens(
        accountId: id,
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      return;
    }
    _legacyAccessToken = accessToken;
    _legacyRefreshToken = refreshToken;
    _loaded = true;
    await Future.wait([
      _storage.write(key: _kAccessKey, value: accessToken),
      _storage.write(key: _kRefreshKey, value: refreshToken),
    ]);
  }

  @override
  Future<void> clearTokens() async {
    // Same ordering guard as updateTokens: don't let a late load resurrect
    // tokens we're clearing.
    await _loadFuture;
    final id = _activeAccountId;
    if (id != null) {
      await clearAccountTokens(id);
      return;
    }
    _legacyAccessToken = null;
    _legacyRefreshToken = null;
    await Future.wait([
      _storage.delete(key: _kAccessKey),
      _storage.delete(key: _kRefreshKey),
    ]);
  }

  @override
  Future<void> clearAccountTokens(String accountId) async {
    await _loadFuture;
    _accessTokens.remove(accountId);
    _refreshTokens.remove(accountId);
    await Future.wait([
      _storage.delete(key: '$_kAccessPrefix$accountId'),
      _storage.delete(key: '$_kRefreshPrefix$accountId'),
    ]);
  }
}
