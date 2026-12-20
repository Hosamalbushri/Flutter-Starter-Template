import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

/// Tracks a session-scoped [CancelToken] attached to outgoing authenticated
/// requests so in-flight calls from a previous account can be cancelled
/// atomically on account switch or sign-out.
@lazySingleton
class SessionRequestCanceller {
  CancelToken _token = CancelToken();

  /// Active token for the current session.
  CancelToken get currentToken => _token;

  /// Cancels all in-flight requests bound to the previous token and rotates to
  /// a fresh [CancelToken] for the next account session.
  void cancelAndReset([String reason = 'Account session changed']) {
    final previous = _token;
    _token = CancelToken();
    if (!previous.isCancelled) {
      previous.cancel(reason);
    }
  }
}

/// Attaches [SessionRequestCanceller.currentToken] to any request that does not
/// already specify a custom [CancelToken].
Interceptor sessionCancelInterceptor(SessionRequestCanceller canceller) =>
    InterceptorsWrapper(
      onRequest: (options, handler) {
        options.cancelToken ??= canceller.currentToken;
        handler.next(options);
      },
    );
