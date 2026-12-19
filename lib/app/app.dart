import 'dart:async';
import 'dart:developer' as developer;

import 'package:analytics/analytics.dart';
import 'package:app_platform/app_platform.dart';
import 'package:app_ui/app_ui.dart';
import 'package:database/database.dart';
// fst:auth:start
import 'package:feature_auth/feature_auth.dart';
// fst:auth:end
// fst:feature:notifications:start
import 'package:feature_notifications/feature_notifications.dart';
// fst:feature:notifications:end
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
// fst:auth:start
import 'package:network/network.dart';
// fst:auth:end
import 'package:shared_contracts/shared_contracts.dart';
// fst:auth:start
import 'package:shared_ui/shared_ui.dart';
// fst:auth:end
import 'package:storage/storage.dart';
import 'package:theme/theme.dart';

import '../core/extensions/build_context_extensions.dart';
import 'di/injection.dart';
import 'di/reader_fallbacks.dart';
import 'feature_module.dart';
import 'features.dart';
import 'router.dart';

class App extends StatefulWidget {
  const App({
    super.key,
    // fst:auth:start
    this.authBloc,
    this.session,
    // fst:auth:end
    this.themeBloc,
    this.features,
    this.navigatorObservers,
    this.videoPlayerService,
    this.appLockStore,
    this.entitlementsReader,
  });

  // fst:auth:start
  final AuthBloc? authBloc;
  final Session? session;
  // fst:auth:end
  final ThemeBloc? themeBloc;

  /// Optional feature overrides — primarily for testing. Defaults to
  /// [enabledFeatures] from `features.dart`.
  final List<FeatureModule>? features;
  final List<NavigatorObserver>? navigatorObservers;
  final VideoPlayerService? videoPlayerService;
  final AppLockStore? appLockStore;
  final EntitlementsReader? entitlementsReader;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  // fst:auth:start
  late final AuthBloc _authBloc;
  // fst:auth:end
  late final ThemeBloc _themeBloc;
  Session? _session;
  // fst:auth:start
  // Whether this State created _session (and so must dispose it). An injected
  // widget.session is owned by the caller and must outlive this widget.
  bool _ownsSession = false;
  // fst:auth:end
  late GoRouter _router;
  late final DeepLinkState _deepLink;
  final ValueNotifier<int> _routerRefresh = ValueNotifier<int>(0);
  late List<FeatureSyncController> _syncControllers;
  late final VideoPlayerService _videoPlayerService;
  late final AppLockStore? _appLockStore;
  late final EntitlementsReader _entitlementsReader;
  late List<FeatureModule> _features;
  String? _activeUserId;
  Set<String> _knownAccountIds = const {};
  bool _syncActive = false;
  Future<void> _accountTransition = Future<void>.value();

  @override
  void initState() {
    super.initState();
    // fst:auth:start
    _authBloc = widget.authBloc ?? getIt<AuthBloc>();
    // fst:auth:end
    _themeBloc = widget.themeBloc ?? getIt<ThemeBloc>();
    // fst:auth:start
    _session =
        widget.session ??
        AuthSession(_authBloc, getIt<SessionTerminationNotifier>());
    _ownsSession = widget.session == null;
    // fst:auth:end
    _features = widget.features ?? enabledFeatures;
    validateFeatureModules(_features);
    _deepLink = DeepLinkState();
    _router = _createRouter();
    _syncControllers = _resolveSyncControllers(_features);
    _activeUserId = _session?.currentUser?.id;
    _knownAccountIds = {
      for (final a in _session?.accounts ?? const <AuthUser>[]) a.id,
    };
    _videoPlayerService =
        widget.videoPlayerService ?? getIt<VideoPlayerService>();
    _appLockStore =
        widget.appLockStore ??
        (getIt.isRegistered<AppLockStore>() ? getIt<AppLockStore>() : null);
    _entitlementsReader =
        widget.entitlementsReader ??
        (getIt.isRegistered<EntitlementsReader>()
            ? getIt<EntitlementsReader>()
            : DefaultFreeEntitlementsReader());
    unawaited(_entitlementsReader.refresh());
    _entitlementsReader.addListener(_onEntitlementsChanged);
    final session = _session;
    if (session != null) {
      session.addListener(_onSessionChanged);
    }
    _setSyncActive(active: _canSync);
  }

  GoRouter _createRouter({String? initialLocation}) => buildRouterWithDeepLink(
    _session,
    refreshListenable: _routerRefresh,
    deepLink: _deepLink,
    initialLocation: initialLocation,
    featureRoutes: [
      // fst:auth:start
      ...authRoutes,
      // fst:auth:end
      for (final f in _features) ...f.routes,
    ],
    // fst:auth:start
    loginLocation: AuthRoutes.login,
    registerLocation: AuthRoutes.register,
    // fst:auth:end
    observers: widget.navigatorObservers ?? [getIt<AnalyticsRouteObserver>()],
  ).router;

  List<FeatureSyncController> _resolveSyncControllers(
    List<FeatureModule> features,
  ) => features
      .map((f) => f.syncController)
      .whereType<FeatureSyncController>()
      .toList(growable: false);

  bool get _canSync {
    final session = _session;
    final hasSession =
        session == null ||
        (session.currentUser != null && !session.isSigningOut);
    return hasSession && _entitlementsReader.hasFeature(PaidFeature.cloudSync);
  }

  void _onEntitlementsChanged() {
    _setSyncActive(active: _canSync);
  }

  void _onSessionChanged() {
    _accountTransition = _accountTransition.then((_) => _handleSessionChange());
  }

  Future<void> _handleSessionChange() async {
    final session = _session;
    final nextUserId = session?.currentUser?.id;
    final nextAccountIds = {
      for (final a in session?.accounts ?? const <AuthUser>[]) a.id,
    };
    final removedAccountIds = _knownAccountIds.difference(nextAccountIds);

    if (nextUserId != _activeUserId) {
      // 1. Cancel in-flight authenticated HTTP requests and stop running syncs
      //    for the previous account before touching any store or DI scope.
      // fst:auth:start
      if (getIt.isRegistered<SessionRequestCanceller>()) {
        getIt<SessionRequestCanceller>().cancelAndReset();
      }
      // fst:auth:end
      await _stopAllSync();

      // 2. Clear in-memory image cache so previous account media never leaks.
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();

      // 3. Switch the account-scoped DI + ObjectBox store when ObjectBox is
      //    registered (skipped in lightweight widget tests without DI).
      if (getIt.isRegistered<ObjectBox>()) {
        await switchAccountScope(nextUserId);
        _syncControllers = _resolveSyncControllers(_features);
      }

      // 4. Refresh entitlements for the newly active account.
      unawaited(_entitlementsReader.refresh());

      // 5. Delete ObjectBox directories and cached entitlements for removed accounts.
      for (final removedId in removedAccountIds) {
        if (getIt.isRegistered<ObjectBox>()) {
          await ObjectBox.deleteAccountStore(removedId).catchError((_) {});
        }
        unawaited(_entitlementsReader.clearAccountCache(removedId));
      }

      final wasSignedInSwitch = _activeUserId != null && nextUserId != null;
      _activeUserId = nextUserId;
      _knownAccountIds = nextAccountIds;
      if (wasSignedInSwitch) {
        final oldRouter = _router;
        _router = _createRouter(initialLocation: '/');
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => oldRouter.dispose(),
        );
      }
      if (mounted) {
        setState(() {});
      }
    } else {
      _knownAccountIds = nextAccountIds;
    }

    _setSyncActive(active: _canSync);
    // Notify GoRouter ONLY after the new ObjectBox store and DI scope are
    // ready so newly mounted routes never touch a closing/closed store.
    _routerRefresh.value++;
  }

  Future<void> _stopAllSync() async {
    _syncActive = false;
    await Future.wait([
      for (final c in _syncControllers)
        c.stop().catchError((Object error, StackTrace stackTrace) {
          developer.log(
            'Feature sync stop failed during account switch',
            name: 'App',
            error: error,
            stackTrace: stackTrace,
          );
        }),
    ]);
  }

  void _setSyncActive({required bool active}) {
    if (active == _syncActive) return;
    _syncActive = active;
    for (final c in _syncControllers) {
      unawaited(
        (active ? c.start() : c.stop()).catchError(
          (Object error, StackTrace stackTrace) {
            developer.log(
              'Feature sync lifecycle failed',
              name: 'App',
              error: error,
              stackTrace: stackTrace,
            );
          },
        ),
      );
    }
  }

  @override
  void dispose() {
    _entitlementsReader.removeListener(_onEntitlementsChanged);
    _session?.removeListener(_onSessionChanged);
    for (final c in _syncControllers) {
      unawaited(
        c.stop().catchError((Object error, StackTrace stackTrace) {
          developer.log(
            'Feature sync stop failed during dispose',
            name: 'App',
            error: error,
            stackTrace: stackTrace,
          );
        }),
      );
    }
    // fst:auth:start
    if (_ownsSession) {
      _session?.dispose();
    }
    // fst:auth:end
    _routerRefresh.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget app = RepositoryProvider<VideoPlayerService>.value(
      value: _videoPlayerService,
      child: MultiBlocProvider(
        providers: [
          // fst:auth:start
          BlocProvider.value(value: _authBloc),
          // fst:auth:end
          BlocProvider.value(value: _themeBloc),
          // fst:feature:notifications:start
          BlocProvider.value(value: getIt<NotificationsBloc>()),
          // fst:feature:notifications:end
        ],
        child: BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, themeState) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            onGenerateTitle: (context) => context.l10n.appTitle,
            theme: AppTheme.light(
              scheme: themeState.scheme,
              fontFamily: themeState.fontFamily,
            ),
            darkTheme: AppTheme.dark(
              scheme: themeState.scheme,
              fontFamily: themeState.fontFamily,
            ),
            themeMode: themeState.mode,
            locale: themeState.locale,
            localeListResolutionCallback: resolveSupportedLocale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              var content = child ?? const SizedBox.shrink();
              // fst:auth:start
              final appLock = _appLockStore;
              if (appLock != null) {
                final l10n = context.l10n;
                content = AppLockGate(
                  listenable: Listenable.merge([appLock, _deepLink]),
                  isLocked: () => _deepLink.splashCompleted && appLock.isLocked,
                  lockoutUntil: () => appLock.lockoutUntil,
                  onUnlock: appLock.unlock,
                  onBackgrounded: appLock.onAppBackgrounded,
                  onResumed: appLock.onAppResumed,
                  isBiometricEnabled: () => appLock.isBiometricEnabled,
                  onBiometricUnlock: () => appLock.authenticateWithBiometrics(
                    localizedReason: l10n.appLockBiometricsReason,
                  ),
                  strings: AppLockStrings(
                    title: l10n.appLockTitle,
                    enterPasscode: l10n.appLockEnterPasscode,
                    setPasscode: l10n.appLockSetPasscode,
                    confirmPasscode: l10n.appLockConfirmPasscode,
                    currentPasscode: l10n.appLockCurrentPasscode,
                    mismatchError: l10n.appLockMismatch,
                    wrongPasscodeError: l10n.appLockWrongPasscode,
                    lockedOutMessage: l10n.appLockLockedOut,
                    cancelLabel: l10n.commonCancel,
                  ),
                  child: content,
                );
              }
              // fst:auth:end
              final scale = themeState.textScale.scale;
              if (scale == null) return content;
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(textScaler: TextScaler.linear(scale)),
                child: content,
              );
            },
            routerConfig: _router,
          ),
        ),
      ),
    );
    // fst:auth:start
    if (_session != null) {
      app = SessionScope(session: _session!, child: app);
    }
    app = EntitlementsScope(entitlements: _entitlementsReader, child: app);
    // fst:auth:end
    return AccountScope(
      accountId: _activeUserId,
      child: DeepLinkScope(deepLink: _deepLink, child: app),
    );
  }
}
