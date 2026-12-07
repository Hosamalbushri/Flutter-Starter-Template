import 'dart:async';

import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:storage/storage.dart';

import 'session_termination_notifier.dart';

/// Outcome of a token-refresh attempt.
///
/// Distinguishes a *transient* failure (offline / timeout / server hiccup —
/// keep the session, retry later) from a genuine auth rejection (the refresh
/// token is dead and the tokens must be cleared).
enum RefreshOutcome { refreshed, networkError, invalidSession }

/// Single-flight refresh per account: concurrent callers for the same account
/// share one in-flight POST so the server doesn't see a stampede during a 401
/// storm, while independent accounts refresh independently without cross-talk.
/// Uses the unauthenticated (`plain`) Dio so the refresh call itself can't
/// recurse through the auth interceptor.
@lazySingleton
class TokenRefresher {
  TokenRefresher(
    this._tokens,
    @Named('plain') this._dio,
    this._sessionTermination,
  );

  static const _legacyKey = '__legacy__';

  final AuthTokenStore _tokens;
  final Dio _dio;
  final SessionTerminationNotifier _sessionTermination;
  final Map<String, Future<RefreshOutcome>> _inflight = {};

  Future<RefreshOutcome> refresh() => refreshFor(_tokens.activeAccountId);

  Future<RefreshOutcome> refreshFor(String? accountId) {
    final key = accountId ?? _legacyKey;
    return _inflight[key] ??= _runFor(
      accountId,
    )..whenComplete(() => _inflight.remove(key));
  }

  Future<RefreshOutcome> _runFor(String? accountId) async {
    final token = accountId != null
        ? _tokens.refreshTokenFor(accountId)
        : _tokens.refreshToken;
    if (token == null) {
      _sessionTermination.notifyTerminated(accountId: accountId);
      return RefreshOutcome.invalidSession;
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/auth/refresh',
        data: {'refresh_token': token},
      );
      final body = response.data;
      final String access;
      final String refresh;
      try {
        if (body == null) throw const FormatException('empty refresh body');
        final a = body['access_token'];
        final r = body['refresh_token'];
        if (a is! String || r is! String) {
          throw const FormatException('missing tokens');
        }
        access = a;
        refresh = r;
      } on Object {
        await _clearTokensFor(accountId);
        _sessionTermination.notifyTerminated(accountId: accountId);
        return RefreshOutcome.invalidSession;
      }

      // If the account was explicitly signed out/removed while the refresh
      // request was in flight, do not resurrect its tokens.
      if (accountId != null && _tokens.refreshTokenFor(accountId) == null) {
        return RefreshOutcome.invalidSession;
      }

      if (accountId != null) {
        await _tokens.saveAccountTokens(
          accountId: accountId,
          accessToken: access,
          refreshToken: refresh,
        );
      } else {
        await _tokens.updateTokens(accessToken: access, refreshToken: refresh);
      }
      _sessionTermination.reset(accountId: accountId);
      return RefreshOutcome.refreshed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await _clearTokensFor(accountId);
        _sessionTermination.notifyTerminated(accountId: accountId);
        return RefreshOutcome.invalidSession;
      }
      return RefreshOutcome.networkError;
    } on Object {
      // Any non-Dio failure — e.g. a secure-storage write throwing while
      // persisting/clearing tokens — must not escape and break the caller's
      // error handling (AuthInterceptor.onError / restoreSession). Treat it as
      // transient so the session is kept and the next trigger retries.
      return RefreshOutcome.networkError;
    }
  }

  Future<void> _clearTokensFor(String? accountId) {
    if (accountId != null) {
      return _tokens.clearAccountTokens(accountId);
    }
    return _tokens.clearTokens();
  }
}
