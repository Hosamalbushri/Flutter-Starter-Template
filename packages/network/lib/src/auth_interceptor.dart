import 'package:dio/dio.dart';
import 'package:storage/storage.dart';

import 'token_refresher.dart';

/// Attaches the persisted access token to outgoing requests and, on 401,
/// transparently refreshes the token once for the originating account and retries
/// the original request.
///
/// Each request is pinned to the `accountId` that was active when it started
/// (`__auth_account_id__` in `extra`) so an account switch in flight can never
/// cause an old request to be retried with the new account's credentials.
///
/// Requests already carrying `__auth_retried__` in their extras skip the retry
/// path so a doomed refresh can never cause an infinite loop.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._tokens, this._refresher, this._dio);

  final AuthTokenStore _tokens;
  final TokenRefresher _refresher;
  final Dio _dio;

  static const _retriedKey = '__auth_retried__';
  static const _accountIdKey = '__auth_account_id__';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final isRetry = options.extra[_retriedKey] == true;
    final String? accountId;
    if (isRetry) {
      accountId = options.extra[_accountIdKey] as String?;
      if (_tokens.activeAccountId != accountId) {
        handler.reject(
          DioException.requestCancelled(
            requestOptions: options,
            reason: 'Account switched before retry',
          ),
        );
        return;
      }
    } else {
      accountId = _tokens.activeAccountId;
      options.extra[_accountIdKey] = accountId;
    }

    final token = accountId != null
        ? _tokens.accessTokenFor(accountId)
        : _tokens.accessToken;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    final request = err.requestOptions;
    final alreadyRetried = request.extra[_retriedKey] == true;

    if (response?.statusCode != 401 ||
        alreadyRetried ||
        request.cancelToken?.isCancelled == true) {
      handler.next(err);
      return;
    }

    final requestAccountId = request.extra[_accountIdKey] as String?;
    if (_tokens.activeAccountId != requestAccountId) {
      handler.next(err);
      return;
    }

    final outcome = await _refresher.refreshFor(requestAccountId);
    if (outcome != RefreshOutcome.refreshed ||
        request.cancelToken?.isCancelled == true ||
        _tokens.activeAccountId != requestAccountId) {
      handler.next(err);
      return;
    }

    final refreshedToken = requestAccountId != null
        ? _tokens.accessTokenFor(requestAccountId)
        : _tokens.accessToken;
    if (refreshedToken == null) {
      handler.next(err);
      return;
    }

    try {
      final retried = await _dio.fetch<dynamic>(
        request
          ..extra[_retriedKey] = true
          ..headers['Authorization'] = 'Bearer $refreshedToken',
      );
      handler.resolve(retried);
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
