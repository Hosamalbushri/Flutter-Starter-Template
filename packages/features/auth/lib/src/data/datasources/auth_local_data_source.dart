import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';

/// Persists the active authentication session — current user, access token,
/// and refresh token — in platform-encrypted storage (Keychain on iOS,
/// EncryptedSharedPreferences/Keystore on Android).
///
/// The current user is cached in memory after the first read; access and
/// refresh token caching is delegated to the injected `AuthTokenStore` in the
/// `storage` package. `load` is awaited once
/// during session restore (see `AuthRepositoryImpl.restoreSession`, driven by
/// the splash screen) before any token-bearing request is made; it is a no-op
/// on subsequent calls.
abstract interface class AuthLocalDataSource {
  AuthUser? get currentUser;
  List<AuthUser> get accounts;
  String? get accessToken;
  String? get refreshToken;
  String? accessTokenFor(String accountId);
  String? refreshTokenFor(String accountId);

  Future<void> load();
  Future<void> setSession({
    required AuthUser user,
    required String accessToken,
    required String refreshToken,
  });
  Future<void> switchAccount(String userId);
  Future<AuthUser?> removeAccount(String userId);
  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<void> clearSession();
}

const _kUserKey = 'auth.user';
const _kAccountsKey = 'auth.accounts';

@LazySingleton(as: AuthLocalDataSource)
class SecureStorageAuthDataSource implements AuthLocalDataSource {
  SecureStorageAuthDataSource(this._storage, this._tokens);

  final FlutterSecureStorage _storage;
  final AuthTokenStore _tokens;

  AuthUser? _user;
  List<AuthUser> _accounts = const [];
  bool _loaded = false;

  @override
  AuthUser? get currentUser => _user;

  @override
  List<AuthUser> get accounts => List.unmodifiable(_accounts);

  @override
  String? get accessToken => _tokens.accessToken;

  @override
  String? get refreshToken => _tokens.refreshToken;

  @override
  String? accessTokenFor(String accountId) => _tokens.accessTokenFor(accountId);

  @override
  String? refreshTokenFor(String accountId) =>
      _tokens.refreshTokenFor(accountId);

  @override
  Future<void> load() async {
    if (_loaded) return;
    await _tokens.load();

    final accountsJson = await _storage.read(key: _kAccountsKey);
    if (accountsJson != null) {
      try {
        final list = jsonDecode(accountsJson) as List<dynamic>;
        _accounts = [
          for (final item in list)
            if (item is Map<String, dynamic>)
              AuthUser(
                id: item['id'] as String,
                username: item['username'] as String,
              ),
        ];
      } on Object {
        _accounts = const [];
        await _storage.delete(key: _kAccountsKey);
      }
    }

    final userJson = await _storage.read(key: _kUserKey);
    if (userJson != null) {
      try {
        final map = jsonDecode(userJson) as Map<String, dynamic>;
        final persistedUser = AuthUser(
          id: map['id'] as String,
          username: map['username'] as String,
        );
        // Migrate legacy single-account installs into the multi-account list.
        if (_accounts.isEmpty) {
          _accounts = [persistedUser];
          final legacyAccess = _tokens.accessToken;
          final legacyRefresh = _tokens.refreshToken;
          if (_tokens.activeAccountId == null &&
              legacyAccess != null &&
              legacyRefresh != null) {
            await _tokens.saveAccountTokens(
              accountId: persistedUser.id,
              accessToken: legacyAccess,
              refreshToken: legacyRefresh,
            );
          }
          await _tokens.setActiveAccount(persistedUser.id);
          await _persistAccounts();
        }
        final activeId = _tokens.activeAccountId ?? persistedUser.id;
        _user =
            _accounts.where((a) => a.id == activeId).firstOrNull ??
            persistedUser;
        await _tokens.setActiveAccount(_user!.id);
      } on Object {
        // Corrupt persisted user — treat as no session rather than throwing on
        // every launch. Drop the bad entry so the next cold start is clean.
        _user = null;
        await _storage.delete(key: _kUserKey);
      }
    } else if (_accounts.isNotEmpty) {
      final activeId = _tokens.activeAccountId;
      _user =
          _accounts.where((a) => a.id == activeId).firstOrNull ??
          _accounts.first;
      await _tokens.setActiveAccount(_user!.id);
    }
    _loaded = true;
  }

  @override
  Future<void> setSession({
    required AuthUser user,
    required String accessToken,
    required String refreshToken,
  }) async {
    _user = user;
    _accounts = [
      ..._accounts.where((a) => a.id != user.id),
      user,
    ];
    _loaded = true;
    await Future.wait([
      _persistActiveUser(user),
      _persistAccounts(),
      _tokens.saveAccountTokens(
        accountId: user.id,
        accessToken: accessToken,
        refreshToken: refreshToken,
      ),
      _tokens.setActiveAccount(user.id),
    ]);
  }

  @override
  Future<void> switchAccount(String userId) async {
    final target = _accounts.where((a) => a.id == userId).firstOrNull;
    if (target == null) return;
    _user = target;
    _loaded = true;
    await Future.wait([
      _persistActiveUser(target),
      _tokens.setActiveAccount(target.id),
    ]);
  }

  @override
  Future<AuthUser?> removeAccount(String userId) async {
    _accounts = _accounts.where((a) => a.id != userId).toList();
    await _tokens.clearAccountTokens(userId);
    if (_user?.id == userId) {
      _user = _accounts.firstOrNull;
      await Future.wait([
        _persistActiveUser(_user),
        _tokens.setActiveAccount(_user?.id),
      ]);
    }
    await _persistAccounts();
    return _user;
  }

  @override
  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) => _tokens.updateTokens(
    accessToken: accessToken,
    refreshToken: refreshToken,
  );

  @override
  Future<void> clearSession() async {
    final ids = [for (final a in _accounts) a.id];
    _user = null;
    _accounts = const [];
    await Future.wait([
      _storage.delete(key: _kUserKey),
      _storage.delete(key: _kAccountsKey),
      _tokens.setActiveAccount(null),
      _tokens.clearTokens(),
      for (final id in ids) _tokens.clearAccountTokens(id),
    ]);
  }

  Future<void> _persistActiveUser(AuthUser? user) {
    if (user == null) {
      return _storage.delete(key: _kUserKey);
    }
    return _storage.write(
      key: _kUserKey,
      value: jsonEncode({'id': user.id, 'username': user.username}),
    );
  }

  Future<void> _persistAccounts() {
    if (_accounts.isEmpty) {
      return _storage.delete(key: _kAccountsKey);
    }
    return _storage.write(
      key: _kAccountsKey,
      value: jsonEncode([
        for (final a in _accounts) {'id': a.id, 'username': a.username},
      ]),
    );
  }
}
