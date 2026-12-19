import 'dart:convert';
import 'dart:typed_data';

import 'package:architecture/architecture.dart';
import 'package:feature_notifications/feature_notifications.dart';
import 'package:feature_notifications/src/data/datasources/push_remote_data_source.dart';
import 'package:feature_notifications/src/data/repositories/push_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network/network.dart';
// `storage` is re-exported/depended on transitively by `network` for `AuthTokenStore`.
// ignore: depend_on_referenced_packages
import 'package:storage/storage.dart';
import 'package:test_utils/test_utils.dart';

typedef _AdapterHandler =
    Future<ResponseBody> Function(RequestOptions options, dynamic decodedBody);

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this._handler);

  final _AdapterHandler _handler;
  final List<
    ({
      RequestOptions options,
      Map<String, dynamic> headers,
      String? rawBody,
      dynamic jsonBody,
    })
  >
  requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    String? rawBody;
    dynamic jsonBody;
    if (requestStream != null) {
      final chunks = await requestStream.toList();
      final bytes = chunks.expand((c) => c).toList();
      if (bytes.isNotEmpty) {
        rawBody = utf8.decode(bytes);
        jsonBody = jsonDecode(rawBody);
      }
    }
    requests.add((
      options: options,
      headers: Map<String, dynamic>.from(options.headers),
      rawBody: rawBody,
      jsonBody: jsonBody,
    ));
    return _handler(options, jsonBody);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody _emptyResponse(int statusCode) =>
    ResponseBody.fromBytes(const [], statusCode);

class _MockAuthTokenStore extends Mock implements AuthTokenStore {}

class _MockTokenRefresher extends Mock implements TokenRefresher {}

void main() {
  group('PushPlatform', () {
    test('maps android and ios and rejects unsupported platforms', () {
      expect(PushPlatform.android.wireValue, 'android');
      expect(PushPlatform.ios.wireValue, 'ios');
      expect(
        PushPlatform.fromOperatingSystem('android'),
        PushPlatform.android,
      );
      expect(PushPlatform.fromOperatingSystem('ios'), PushPlatform.ios);
      expect(
        () => PushPlatform.fromOperatingSystem('windows'),
        throwsUnsupportedError,
      );
      expect(
        () => PushPlatform.fromOperatingSystem('linux'),
        throwsUnsupportedError,
      );
      expect(
        () => PushPlatform.fromOperatingSystem('macos'),
        throwsUnsupportedError,
      );
    });
  });

  group('PushRepositoryImpl HTTP contracts', () {
    late Dio dio;
    late _MockAuthTokenStore tokenStore;
    late _MockTokenRefresher tokenRefresher;
    late _FakeHttpAdapter adapter;
    late PushRepositoryImpl repository;

    setUp(() {
      dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.test',
          contentType: 'application/json',
        ),
      );
      tokenStore = _MockAuthTokenStore();
      tokenRefresher = _MockTokenRefresher();
      when(() => tokenStore.activeAccountId).thenReturn('user-1');
      when(() => tokenStore.accessTokenFor('user-1')).thenReturn('jwt-token-1');
      dio.interceptors.add(AuthInterceptor(tokenStore, tokenRefresher, dio));
    });

    void useAdapter(_AdapterHandler handler) {
      adapter = _FakeHttpAdapter(handler);
      dio.httpClientAdapter = adapter;
      repository = PushRepositoryImpl(PushRemoteDataSource(dio));
    }

    test(
      'registerInstallation sends PUT /api/push/installation with exact JSON and parses 200',
      () async {
        useAdapter((options, body) async {
          return _jsonResponse(200, {
            'installation_id': 'inst-123',
            'platform': 'android',
            'is_active': false,
          });
        });

        final result = await repository.registerInstallation(
          installationId: 'inst-123',
          platform: PushPlatform.android,
          fcmToken: 'fcm-abc',
        );

        final ok = result as Ok<PushInstallationStatus>;
        expect(ok.value.installationId, 'inst-123');
        expect(ok.value.platform, PushPlatform.android);
        expect(ok.value.isActive, isFalse);

        final req = adapter.requests.single;
        expect(req.options.method, 'PUT');
        expect(req.options.path, '/api/push/installation');
        expect(req.options.headers['Authorization'], 'Bearer jwt-token-1');
        expect(req.jsonBody, {
          'installation_id': 'inst-123',
          'fcm_token': 'fcm-abc',
          'platform': 'android',
        });
        expect((req.jsonBody as Map).containsKey('user_id'), isFalse);
        expect((req.jsonBody as Map).containsKey('session_id'), isFalse);
      },
    );

    test(
      'registerInstallation preserves explicit JSON null for fcm_token',
      () async {
        useAdapter((options, body) async {
          return _jsonResponse(200, {
            'installation_id': 'inst-123',
            'platform': 'ios',
            'is_active': true,
          });
        });

        final result = await repository.registerInstallation(
          installationId: 'inst-123',
          platform: PushPlatform.ios,
          fcmToken: null,
        );

        final ok = result as Ok<PushInstallationStatus>;
        expect(ok.value.platform, PushPlatform.ios);
        expect(ok.value.isActive, isTrue);

        final req = adapter.requests.single;
        final bodyMap = req.jsonBody as Map<String, dynamic>;
        expect(bodyMap.containsKey('fcm_token'), isTrue);
        expect(bodyMap['fcm_token'], isNull);
        expect(bodyMap['platform'], 'ios');
      },
    );

    test(
      'activateAccount sends PUT /api/push/installation/active-account and parses 200',
      () async {
        useAdapter((options, body) async {
          return _jsonResponse(200, {
            'installation_id': 'inst-123',
            'platform': 'android',
            'is_active': true,
          });
        });

        final result = await repository.activateAccount(
          installationId: 'inst-123',
        );

        final ok = result as Ok<PushInstallationStatus>;
        expect(ok.value.installationId, 'inst-123');
        expect(ok.value.isActive, isTrue);

        final req = adapter.requests.single;
        expect(req.options.method, 'PUT');
        expect(req.options.path, '/api/push/installation/active-account');
        expect(req.options.headers['Authorization'], 'Bearer jwt-token-1');
        expect(req.jsonBody, {'installation_id': 'inst-123'});
      },
    );

    test(
      'removeSubscription sends DELETE /api/push/installation/subscription and handles 204',
      () async {
        useAdapter((options, body) async => _emptyResponse(204));

        final result = await repository.removeSubscription(
          installationId: 'inst-123',
        );

        expect(result, isA<Ok<void>>());
        final req = adapter.requests.single;
        expect(req.options.method, 'DELETE');
        expect(req.options.path, '/api/push/installation/subscription');
        expect(req.options.headers['Authorization'], 'Bearer jwt-token-1');
        expect(req.jsonBody, {'installation_id': 'inst-123'});
      },
    );

    test(
      'removeInstallation sends DELETE /api/push/installation and handles 204',
      () async {
        useAdapter((options, body) async => _emptyResponse(204));

        final result = await repository.removeInstallation(
          installationId: 'inst-123',
        );

        expect(result, isA<Ok<void>>());
        final req = adapter.requests.single;
        expect(req.options.method, 'DELETE');
        expect(req.options.path, '/api/push/installation');
        expect(req.options.headers['Authorization'], 'Bearer jwt-token-1');
        expect(req.jsonBody, {'installation_id': 'inst-123'});
      },
    );

    test(
      'retries with refreshed token via AuthInterceptor on initial 401',
      () async {
        var callCount = 0;
        when(() => tokenRefresher.refreshFor('user-1')).thenAnswer((_) async {
          when(
            () => tokenStore.accessTokenFor('user-1'),
          ).thenReturn('jwt-token-refreshed');
          return RefreshOutcome.refreshed;
        });

        useAdapter((options, body) async {
          callCount++;
          if (callCount == 1) {
            return _jsonResponse(401, {
              'code': 'unauthenticated',
              'message': 'Access token is invalid or expired.',
            });
          }
          return _jsonResponse(200, {
            'installation_id': 'inst-123',
            'platform': 'android',
            'is_active': true,
          });
        });

        final result = await repository.activateAccount(
          installationId: 'inst-123',
        );

        expect(result, isA<Ok<PushInstallationStatus>>());
        expect(adapter.requests, hasLength(2));
        expect(
          adapter.requests[0].headers['Authorization'],
          'Bearer jwt-token-1',
        );
        expect(
          adapter.requests[1].headers['Authorization'],
          'Bearer jwt-token-refreshed',
        );
      },
    );

    test('maps 400, 401, 404, 409, and 500 responses to Failures', () async {
      when(
        () => tokenRefresher.refreshFor('user-1'),
      ).thenAnswer((_) async => RefreshOutcome.invalidSession);

      final cases = <({int status, String message, Type expectedType})>[
        (
          status: 400,
          message: 'platform must be android or ios',
          expectedType: ValidationFailure,
        ),
        (
          status: 401,
          message: 'Session is invalid or revoked.',
          expectedType: NoSessionFailure,
        ),
        (
          status: 404,
          message: 'Push installation or subscription not found.',
          expectedType: NotFoundFailure,
        ),
        (
          status: 409,
          message: 'Push installation conflict.',
          expectedType: UnknownFailure,
        ),
        (
          status: 500,
          message: 'Failed to register push installation.',
          expectedType: UnknownFailure,
        ),
      ];

      for (final tc in cases) {
        useAdapter(
          (options, body) async => _jsonResponse(tc.status, {
            'code': 'err',
            'message': tc.message,
          }),
        );

        final result = await repository.registerInstallation(
          installationId: 'inst-123',
          platform: PushPlatform.android,
          fcmToken: 'tok',
        );

        expect(result, isA<Err<PushInstallationStatus>>());
        final err = result as Err<PushInstallationStatus>;
        expect(err.failure.runtimeType, tc.expectedType);
        expect(err.failure.message, tc.message);
      }
    });

    test(
      'rejects empty installationId or whitespace fcmToken before network call',
      () async {
        useAdapter((options, body) async {
          fail('Should not hit network');
        });

        final emptyIdResult = await repository.activateAccount(
          installationId: '   ',
        );
        expect(emptyIdResult, isA<Err<PushInstallationStatus>>());
        expect(
          (emptyIdResult as Err).failure,
          isA<ValidationFailure>(),
        );

        final emptyTokenResult = await repository.registerInstallation(
          installationId: 'inst-123',
          platform: PushPlatform.android,
          fcmToken: '   ',
        );
        expect(emptyTokenResult, isA<Err<PushInstallationStatus>>());
        expect(
          (emptyTokenResult as Err).failure,
          isA<ValidationFailure>(),
        );
        expect(adapter.requests, isEmpty);
      },
    );
  });
}
