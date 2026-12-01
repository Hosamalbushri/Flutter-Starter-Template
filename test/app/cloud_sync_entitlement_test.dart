import 'dart:async';

import 'package:analytics/analytics.dart';
import 'package:architecture/architecture.dart';
import 'package:feature_auth/feature_auth.dart';
import 'package:feature_home/feature_home.dart';
import 'package:feature_notifications/feature_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_starter_template/app/app.dart';
import 'package:flutter_starter_template/app/di/injection.dart';
import 'package:flutter_starter_template/app/feature_module.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network/network.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';
import 'package:theme/theme.dart';

import '../test_utils.dart';

final class _SpySyncController implements FeatureSyncController {
  int startCalls = 0;
  int stopCalls = 0;

  @override
  Future<void> start() async => startCalls++;

  @override
  Future<void> stop() async => stopCalls++;
}

final class _SpySyncModule extends FeatureModule {
  const _SpySyncModule(this.controller);

  final _SpySyncController controller;

  @override
  String get id => 'spy_sync';

  @override
  FeatureSyncController get syncController => controller;
}

class _MutableEntitlementsReader extends ChangeNotifier
    implements EntitlementsReader {
  bool _cloudSyncUnlocked = false;

  void setCloudSyncUnlocked({required bool unlocked}) {
    _cloudSyncUnlocked = unlocked;
    notifyListeners();
  }

  @override
  SubscriptionPlan get currentPlan =>
      _cloudSyncUnlocked ? SubscriptionPlan.pro : SubscriptionPlan.free;

  @override
  DateTime? get expiresAt => null;

  @override
  bool get isOfflineGraceActive => false;

  @override
  bool hasFeature(PaidFeature feature) =>
      feature == PaidFeature.cloudSync && _cloudSyncUnlocked;

  @override
  bool hasFeatureId(String featureId) =>
      featureId == PaidFeature.cloudSync.id && _cloudSyncUnlocked;

  @override
  QuotaStatus quotaFor(QuotaKey key) =>
      const QuotaStatus(limit: QuotaStatus.unlimited, used: 0);

  @override
  QuotaStatus quotaForKey(String key) =>
      const QuotaStatus(limit: QuotaStatus.unlimited, used: 0);

  @override
  bool canConsume(QuotaKey key, {int amount = 1}) => true;

  @override
  bool canConsumeKey(String key, {int amount = 1}) => true;

  @override
  void syncLocalUsage(QuotaKey key, int used) {}

  @override
  void syncLocalUsageKey(String key, int used) {}

  @override
  void adjustLocalUsage(QuotaKey key, int delta) {}

  @override
  void adjustLocalUsageKey(String key, int delta) {}

  @override
  Future<void> refresh() async {}

  @override
  Future<void> clearAccountCache(String userId) async {}
}

void main() {
  late MockAuthBloc authBloc;
  late StreamController<AuthState> authStateController;
  late ThemeBloc themeBloc;
  late HomeBloc homeBloc;

  setUpAll(() {
    registerFallbackValue(
      const AuthSignInRequested(username: '', password: ''),
    );
  });

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final analytics = MockAnalyticsService();
    stubAnalyticsService(analytics);

    authStateController = StreamController<AuthState>.broadcast();
    getIt.registerSingleton<SessionTerminationNotifier>(
      SessionTerminationNotifier(),
    );
    const signedInState = AuthState.authenticated(
      AuthUser(id: 'u1', username: 'alice'),
    );
    authBloc = MockAuthBloc();
    when(() => authBloc.state).thenReturn(signedInState);
    when(() => authBloc.stream).thenAnswer((_) => authStateController.stream);
    when(() => authBloc.close()).thenAnswer((_) async {});
    when(() => authBloc.add(any())).thenReturn(null);

    getIt.registerSingleton<AnalyticsRouteObserver>(
      AnalyticsRouteObserver(analytics),
    );
    themeBloc = ThemeBloc(await SharedPreferences.getInstance(), analytics);

    final bookmarkStats = MockBookmarkStatsReader();
    when(bookmarkStats.call).thenAnswer((_) async => const Ok(BookmarkStats()));
    final collectionsReader = MockCollectionsReader();
    when(
      collectionsReader.call,
    ).thenAnswer((_) async => const Ok<List<CollectionSummary>>([]));
    homeBloc = HomeBloc(bookmarkStats, collectionsReader);
    getIt.registerFactory<HomeBloc>(() => homeBloc);

    final notificationsBloc = MockNotificationsBloc();
    when(() => notificationsBloc.state).thenReturn(const NotificationsState());
    getIt.registerFactory<NotificationsBloc>(() => notificationsBloc);
  });

  tearDown(() async {
    await getIt.reset();
    if (!homeBloc.isClosed) {
      await homeBloc.close();
    }
    await themeBloc.close();
    await authStateController.close();
  });

  testWidgets('blocks cloud sync on free plan and starts it when unlocked', (
    tester,
  ) async {
    final spySync = _SpySyncController();
    final entitlements = _MutableEntitlementsReader();

    await tester.pumpWidget(
      App(
        authBloc: authBloc,
        themeBloc: themeBloc,
        entitlementsReader: entitlements,
        videoPlayerService: MockVideoPlayerService(),
        features: [_SpySyncModule(spySync)],
      ),
    );
    await tester.pump();

    expect(spySync.startCalls, 0);

    entitlements.setCloudSyncUnlocked(unlocked: true);
    await tester.pump();

    expect(spySync.startCalls, 1);

    entitlements.setCloudSyncUnlocked(unlocked: false);
    await tester.pump();

    expect(spySync.stopCalls, 1);

    // Drain SplashScreen's 2s bootstrap timer before test teardown.
    await tester.pump(const Duration(seconds: 3));
  });
}
