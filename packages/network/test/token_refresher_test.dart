import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:network/network.dart';
import 'package:storage/storage.dart';
import 'package:test_utils/test_utils.dart';

class _MockTokenStore extends Mock implements AuthTokenStore {}

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockTokenStore tokens;
  late _MockDio dio;
  late TokenRefresher refresher;
  late SessionTerminationNotifier sessionTermination;

  Response<Map<String, dynamic>> okResponse(Map<String, dynamic>? body) =>
      Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/api/auth/refresh'),
        statusCode: 200,
        data: body,
      );

  DioException dioError({int? status, DioExceptionType? type}) => DioException(
    requestOptions: RequestOptions(path: '/api/auth/refresh'),
    type: type ?? DioExceptionType.badResponse,
    response: status == null
        ? null
        : Response<dynamic>(
            requestOptions: RequestOptions(path: '/api/auth/refresh'),
            statusCode: status,
          ),
  );

  setUp(() {
    tokens = _MockTokenStore();
    dio = _MockDio();
    sessionTermination = SessionTerminationNotifier();
    refresher = TokenRefresher(tokens, dio, sessionTermination);
    when(() => tokens.clearTokens()).thenAnswer((_) async {});
    when(
      () => tokens.updateTokens(
        accessToken: any(named: 'accessToken'),
        refreshToken: any(named: 'refreshToken'),
      ),
    ).thenAnswer((_) async {});
  });

  void stubPost(Object Function() answer) {
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer((_) {
      final result = answer();
      if (result is DioException) throw result;
      return Future.value(result as Response<Map<String, dynamic>>);
    });
  }

  test(
    'returns invalidSession and does not POST when no refresh token',
    () async {
      when(() => tokens.refreshToken).thenReturn(null);

      expect(await refresher.refresh(), RefreshOutcome.invalidSession);
      verifyNever(
        () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
      );
    },
  );

  test('refreshes and persists new tokens on success', () async {
    when(() => tokens.refreshToken).thenReturn('old');
    stubPost(
      () => okResponse({
        'access_token': 'new-access',
        'refresh_token': 'new-refresh',
        'expires_in': 3600,
      }),
    );

    expect(await refresher.refresh(), RefreshOutcome.refreshed);
    verify(
      () => tokens.updateTokens(
        accessToken: 'new-access',
        refreshToken: 'new-refresh',
      ),
    ).called(1);
    verifyNever(() => tokens.clearTokens());
  });

  test('keeps session (networkError) on connection error', () async {
    when(() => tokens.refreshToken).thenReturn('old');
    stubPost(() => dioError(type: DioExceptionType.connectionError));

    expect(await refresher.refresh(), RefreshOutcome.networkError);
    verifyNever(() => tokens.clearTokens());
  });

  test('keeps session (networkError) on a 5xx server error', () async {
    when(() => tokens.refreshToken).thenReturn('old');
    stubPost(() => dioError(status: 503));

    expect(await refresher.refresh(), RefreshOutcome.networkError);
    verifyNever(() => tokens.clearTokens());
  });

  test('clears tokens (invalidSession) on 401', () async {
    when(() => tokens.refreshToken).thenReturn('old');
    stubPost(() => dioError(status: 401));

    expect(await refresher.refresh(), RefreshOutcome.invalidSession);
    verify(() => tokens.clearTokens()).called(1);
    expect(sessionTermination.isTerminated, isTrue);
  });

  test(
    'emits one termination for repeated invalid-session notifications',
    () async {
      var notifications = 0;
      sessionTermination.terminations.listen((_) => notifications++);
      sessionTermination
        ..notifyTerminated()
        ..notifyTerminated();

      expect(notifications, 1);
    },
  );

  test('clears tokens (invalidSession) on a null body', () async {
    when(() => tokens.refreshToken).thenReturn('old');
    stubPost(() => okResponse(null));

    expect(await refresher.refresh(), RefreshOutcome.invalidSession);
    verify(() => tokens.clearTokens()).called(1);
  });

  test(
    'clears tokens (invalidSession) on a malformed body, without throwing',
    () async {
      when(() => tokens.refreshToken).thenReturn('old');
      stubPost(() => okResponse({'unexpected': 'shape'}));

      expect(await refresher.refresh(), RefreshOutcome.invalidSession);
      verify(() => tokens.clearTokens()).called(1);
      verifyNever(
        () => tokens.updateTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
        ),
      );
    },
  );

  test('single-flight: concurrent callers share one POST', () async {
    when(() => tokens.refreshToken).thenReturn('old');
    final completer = Completer<Response<Map<String, dynamic>>>();
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer((_) => completer.future);

    final f1 = refresher.refresh();
    final f2 = refresher.refresh();
    expect(f1, same(f2));

    completer.complete(
      okResponse({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 1}),
    );
    await f1;

    verify(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).called(1);
  });

  test(
    'returns networkError when a token-store write throws (non-Dio)',
    () async {
      when(() => tokens.refreshToken).thenReturn('old');
      stubPost(() => okResponse({'access_token': 'a', 'refresh_token': 'r'}));
      // Secure-storage I/O can throw (e.g. a PlatformException). The refresher
      // must not let it escape — that would break AuthInterceptor.onError and
      // make restoreSession throw instead of returning a Result.
      when(
        () => tokens.updateTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
        ),
      ).thenThrow(Exception('keychain locked'));

      expect(await refresher.refresh(), RefreshOutcome.networkError);
    },
  );

  group('multi-account isolation', () {
    test(
      'concurrent refreshFor different accounts issues independent POSTs and '
      'rotates tokens per account',
      () async {
        when(() => tokens.refreshTokenFor('a')).thenReturn('r-a-old');
        when(() => tokens.refreshTokenFor('b')).thenReturn('r-b-old');
        when(
          () => tokens.saveAccountTokens(
            accountId: any(named: 'accountId'),
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
          ),
        ).thenAnswer((_) async {});

        final completerA = Completer<Response<Map<String, dynamic>>>();
        final completerB = Completer<Response<Map<String, dynamic>>>();
        when(
          () => dio.post<Map<String, dynamic>>(
            any(),
            data: {'refresh_token': 'r-a-old'},
          ),
        ).thenAnswer((_) => completerA.future);
        when(
          () => dio.post<Map<String, dynamic>>(
            any(),
            data: {'refresh_token': 'r-b-old'},
          ),
        ).thenAnswer((_) => completerB.future);

        final fA = refresher.refreshFor('a');
        final fB = refresher.refreshFor('b');
        expect(fA, isNot(same(fB)));

        completerB.complete(
          okResponse({'access_token': 'a-b-new', 'refresh_token': 'r-b-new'}),
        );
        completerA.complete(
          okResponse({'access_token': 'a-a-new', 'refresh_token': 'r-a-new'}),
        );

        expect(await fA, RefreshOutcome.refreshed);
        expect(await fB, RefreshOutcome.refreshed);

        verify(
          () => tokens.saveAccountTokens(
            accountId: 'a',
            accessToken: 'a-a-new',
            refreshToken: 'r-a-new',
          ),
        ).called(1);
        verify(
          () => tokens.saveAccountTokens(
            accountId: 'b',
            accessToken: 'a-b-new',
            refreshToken: 'r-b-new',
          ),
        ).called(1);
      },
    );

    test(
      'late refresh response after switching active account writes to the '
      'originating account, not the new active account',
      () async {
        when(() => tokens.activeAccountId).thenReturn('a');
        when(() => tokens.refreshTokenFor('a')).thenReturn('r-a-old');
        when(
          () => tokens.saveAccountTokens(
            accountId: any(named: 'accountId'),
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
          ),
        ).thenAnswer((_) async {});

        final completer = Completer<Response<Map<String, dynamic>>>();
        when(
          () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
        ).thenAnswer((_) => completer.future);

        final future = refresher.refreshFor('a');

        // User switches to account B while A's refresh is still in flight.
        when(() => tokens.activeAccountId).thenReturn('b');

        completer.complete(
          okResponse({'access_token': 'a-a-new', 'refresh_token': 'r-a-new'}),
        );
        expect(await future, RefreshOutcome.refreshed);

        verify(
          () => tokens.saveAccountTokens(
            accountId: 'a',
            accessToken: 'a-a-new',
            refreshToken: 'r-a-new',
          ),
        ).called(1);
        verifyNever(
          () => tokens.saveAccountTokens(
            accountId: 'b',
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
          ),
        );
        verifyNever(
          () => tokens.updateTokens(
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
          ),
        );
      },
    );

    test(
      'failed refresh for account A after switching to B clears only A and '
      'notifies termination for A only',
      () async {
        when(() => tokens.activeAccountId).thenReturn('a');
        when(() => tokens.refreshTokenFor('a')).thenReturn('r-a-old');
        when(() => tokens.clearAccountTokens('a')).thenAnswer((_) async {});

        final completer = Completer<Response<Map<String, dynamic>>>();
        when(
          () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
        ).thenAnswer((_) => completer.future);

        final terminated = <String?>[];
        final sub = sessionTermination.accountTerminations.listen(
          terminated.add,
        );
        addTearDown(sub.cancel);

        final future = refresher.refreshFor('a');

        // Switch to B before A's refresh fails with 401.
        when(() => tokens.activeAccountId).thenReturn('b');
        completer.completeError(
          DioException(
            requestOptions: RequestOptions(path: '/api/auth/refresh'),
            type: DioExceptionType.badResponse,
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: '/api/auth/refresh'),
              statusCode: 401,
            ),
          ),
        );

        expect(await future, RefreshOutcome.invalidSession);
        verify(() => tokens.clearAccountTokens('a')).called(1);
        verifyNever(() => tokens.clearAccountTokens('b'));
        verifyNever(() => tokens.clearTokens());
        expect(terminated, ['a']);
        expect(sessionTermination.isAccountTerminated('a'), isTrue);
        expect(sessionTermination.isAccountTerminated('b'), isFalse);
      },
    );

    test(
      'does not resurrect tokens if account was removed while refresh was in '
      'flight',
      () async {
        when(() => tokens.refreshTokenFor('a')).thenReturn('r-a-old');
        final completer = Completer<Response<Map<String, dynamic>>>();
        when(
          () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
        ).thenAnswer((_) => completer.future);

        final future = refresher.refreshFor('a');

        // Account A is signed out while refresh is in flight.
        when(() => tokens.refreshTokenFor('a')).thenReturn(null);
        completer.complete(
          okResponse({'access_token': 'a-a-new', 'refresh_token': 'r-a-new'}),
        );

        expect(await future, RefreshOutcome.invalidSession);
        verifyNever(
          () => tokens.saveAccountTokens(
            accountId: any(named: 'accountId'),
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
          ),
        );
      },
    );
  });
}
