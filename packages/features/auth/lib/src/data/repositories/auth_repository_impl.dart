import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:network/network.dart';

import 'package:shared_contracts/shared_contracts.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_data_source.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/change_password_request.dart';
import '../models/refresh_token_request.dart';
import '../models/register_request.dart';
import '../models/sign_in_request.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(
    this._remote,
    this._local,
    this._refresher,
    this._sessionTermination, [
    @Named('plain') this._plainRemote,
  ]);

  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;
  final TokenRefresher _refresher;
  final SessionTerminationNotifier _sessionTermination;
  final AuthRemoteDataSource? _plainRemote;

  AuthRemoteDataSource get _publicRemote => _plainRemote ?? _remote;

  @override
  AuthUser? get currentUser => _local.currentUser;

  @override
  List<AuthUser> get accounts => _local.accounts;

  @override
  Future<Result<AuthUser>> signIn({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _publicRemote.signIn(
        SignInRequest(username: username, password: password),
      );
      final user = response.user.toDomain();
      await _local.setSession(
        user: user,
        accessToken: response.accessToken,
        refreshToken: response.refreshToken,
      );
      _sessionTermination.reset(accountId: user.id);
      return Ok(user);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object {
      // A malformed response body makes the parse throw a non-Dio error; map
      // it to a failure instead of letting it escape into the bloc.
      return const Err(UnknownFailure('Unexpected server response'));
    }
  }

  @override
  Future<Result<AuthUser>> register({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _publicRemote.register(
        RegisterRequest(username: username, password: password),
      );
      final user = response.user.toDomain();
      await _local.setSession(
        user: user,
        accessToken: response.accessToken,
        refreshToken: response.refreshToken,
      );
      _sessionTermination.reset(accountId: user.id);
      return Ok(user);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object {
      // A malformed response body makes the parse throw a non-Dio error; map
      // it to a failure instead of letting it escape into the bloc.
      return const Err(UnknownFailure('Unexpected server response'));
    }
  }

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _remote.changePassword(
        ChangePasswordRequest(
          currentPassword: currentPassword,
          newPassword: newPassword,
        ),
      );
      return const Ok(null);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    }
  }

  @override
  Future<Result<void>> signOut() async {
    final activeId = _local.currentUser?.id;
    final refreshToken = activeId != null
        ? (_local.refreshTokenFor(activeId) ?? _local.refreshToken)
        : _local.refreshToken;
    final accessToken = activeId != null
        ? (_local.accessTokenFor(activeId) ?? _local.accessToken)
        : _local.accessToken;
    if (refreshToken != null) {
      try {
        await _publicRemote.signOut(
          RefreshTokenRequest(refreshToken: refreshToken),
          authorization: accessToken != null ? 'Bearer $accessToken' : null,
        );
      } on DioException {
        // Best-effort: drop the local session even if the server call fails so
        // the user isn't stuck signed in after a network blip.
      }
    }
    await _local.clearSession();
    _sessionTermination.reset();
    return const Ok(null);
  }

  @override
  Future<Result<void>> expireSession() async {
    final activeId = _local.currentUser?.id;
    if (activeId != null) {
      await _local.removeAccount(activeId);
      _sessionTermination.reset(accountId: activeId);
    } else {
      await _local.clearSession();
      _sessionTermination.reset();
    }
    return const Ok(null);
  }

  @override
  Future<Result<AuthUser?>> expireAccountSession(String userId) async {
    await _local.load();
    final nextUser = await _local.removeAccount(userId);
    _sessionTermination.reset(accountId: userId);
    if (nextUser != null) {
      _sessionTermination.reset(accountId: nextUser.id);
    }
    return Ok(nextUser);
  }

  @override
  Future<Result<void>> deleteAccount() async {
    final deletedId = _local.currentUser?.id;
    try {
      await _remote.deleteAccount();
      // Only drop the local session once the server confirms deletion, so a
      // failed request leaves the user signed in to retry.
      if (deletedId != null) {
        await _local.removeAccount(deletedId);
      } else {
        await _local.clearSession();
      }
      return const Ok(null);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    }
  }

  @override
  Future<Result<AuthUser>> switchAccount(String userId) async {
    await _local.load();
    final target = _local.accounts.where((a) => a.id == userId).firstOrNull;
    if (target == null) {
      return const Err(NoSessionFailure());
    }
    await _local.switchAccount(userId);
    _sessionTermination.reset(accountId: userId);
    return Ok(target);
  }

  @override
  Future<Result<AuthUser?>> signOutAccount(String userId) async {
    await _local.load();
    final refreshToken =
        _local.refreshTokenFor(userId) ??
        (_local.currentUser?.id == userId ? _local.refreshToken : null);
    final accessToken =
        _local.accessTokenFor(userId) ??
        (_local.currentUser?.id == userId ? _local.accessToken : null);
    if (refreshToken != null) {
      try {
        await _publicRemote.signOut(
          RefreshTokenRequest(refreshToken: refreshToken),
          authorization: accessToken != null ? 'Bearer $accessToken' : null,
        );
      } on DioException {
        // Best-effort remote sign-out.
      }
    }
    final nextUser = await _local.removeAccount(userId);
    _sessionTermination.reset(accountId: userId);
    if (nextUser != null) {
      _sessionTermination.reset(accountId: nextUser.id);
    }
    return Ok(nextUser);
  }

  @override
  Future<Result<AuthUser>> restoreSession() async {
    await _local.load();
    var user = _local.currentUser;
    while (user != null) {
      final refreshToken =
          _local.refreshTokenFor(user.id) ?? _local.refreshToken;
      if (refreshToken == null) {
        user = await _local.removeAccount(user.id);
        continue;
      }
      final outcome = await _refresher.refreshFor(user.id);
      switch (outcome) {
        case RefreshOutcome.refreshed:
          return Ok(user);
        case RefreshOutcome.networkError:
          // Offline or a transient server error at launch. Restore the session
          // optimistically and let AuthInterceptor refresh lazily on the first
          // 401 once connectivity returns. Wiping a possibly-valid session here
          // is what forced offline users to re-login.
          return Ok(user);
        case RefreshOutcome.invalidSession:
          // Remove only the expired account and try the next saved account.
          user = await _local.removeAccount(user.id);
      }
    }
    return const Err(NoSessionFailure('Session expired.'));
  }

  Failure _mapDioError(DioException e) {
    final status = e.response?.statusCode;
    if (status == 401) {
      final message =
          _extractMessage(e.response?.data) ?? 'Invalid username or password.';
      return InvalidCredentialsFailure(message);
    }
    return UnknownFailure(e.message ?? 'Network error');
  }

  String? _extractMessage(Object? body) {
    if (body is Map<String, dynamic>) {
      final message = body['message'];
      if (message is String) return message;
    }
    return null;
  }
}
