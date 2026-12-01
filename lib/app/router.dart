import 'package:app_ui/app_ui.dart';
// fst:auth:start
import 'package:feature_auth/feature_auth.dart';
// fst:auth:end
import 'package:feature_home/feature_home.dart';
// fst:feature:notifications:start
import 'package:feature_notifications/feature_notifications.dart';
// fst:feature:notifications:end
import 'package:feature_profile/feature_profile.dart';
import 'package:feature_splash/feature_splash.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';

import 'di/injection.dart';
import 'features.dart';
import 'widgets/app_shell.dart';

part 'router.g.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

@TypedStatefulShellRoute<AppShellRouteData>(
  branches: <TypedStatefulShellBranch<StatefulShellBranchData>>[
    TypedStatefulShellBranch<HomeBranchData>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<HomeRoute>(path: '/', name: 'home'),
      ],
    ),
    TypedStatefulShellBranch<HubBranchData>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<WorkspaceHubRoute>(path: '/hub', name: 'hub'),
      ],
    ),
    TypedStatefulShellBranch<ProfileBranchData>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<ProfileRoute>(
          path: '/profile',
          name: 'profile',
          routes: <TypedRoute<RouteData>>[
            // fst:auth:start
            TypedGoRoute<ChangePasswordRoute>(
              path: 'change-password',
              name: 'change-password',
            ),
            // fst:auth:end
            TypedGoRoute<SystemSettingsRoute>(
              path: 'system-settings',
              name: 'system-settings',
            ),
            TypedGoRoute<AppLockSettingsRoute>(
              path: 'app-lock',
              name: 'app-lock',
            ),
          ],
        ),
      ],
    ),
  ],
)
class AppShellRouteData extends StatefulShellRouteData {
  const AppShellRouteData();

  @override
  Widget builder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) {
    final accountId = AccountScope.maybeOf(context) ?? activeStoreAccountId;
    final topLevelPaths = <String>{
      const HomeRoute().location,
      const WorkspaceHubRoute().location,
      const ProfileRoute().location,
    };
    final hideBottomNavigation = !topLevelPaths.contains(state.uri.path);
    return AppShell(
      key: ValueKey('shell-${accountId ?? 'guest'}'),
      navigationShell: navigationShell,
      hideBottomNavigation: hideBottomNavigation,
    );
  }
}

class HomeBranchData extends StatefulShellBranchData {
  const HomeBranchData();
}

class HubBranchData extends StatefulShellBranchData {
  const HubBranchData();
}

class ProfileBranchData extends StatefulShellBranchData {
  const ProfileBranchData();
}

@TypedGoRoute<SplashRoute>(path: '/splash', name: 'splash')
class SplashRoute extends GoRouteData with $SplashRoute {
  const SplashRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => SplashScreen(
    onRestored: (context) {
      DeepLinkScope.of(context).splashCompleted = true;
      const HomeRoute().go(context);
    },
  );
}

class HomeRoute extends GoRouteData with $HomeRoute {
  const HomeRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => const HomeScreen();
}

class WorkspaceHubRoute extends GoRouteData with $WorkspaceHubRoute {
  const WorkspaceHubRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    return WorkspaceHubScreen(
      entries: enabledHubEntries,
      title: isAr ? 'الخدمات' : 'Workspace',
      allTabLabel: isAr ? 'الكل' : 'All',
      searchHint: isAr ? 'ابحث في الخدمات...' : 'Search services...',
      heroTitle: isAr ? 'مركز الخدمات والأدوات' : 'Services & Tools Hub',
      heroSubtitle: isAr
          ? 'وصول سريع لجميع الميزات والأدوات المفعّلة في التطبيق'
          : 'Quick access to all enabled modules and utilities',
      featuredLabel: isAr ? 'أداة متكاملة' : 'Featured',
      gridViewTooltip: isAr ? 'عرض كشبكة' : 'Grid view',
      listViewTooltip: isAr ? 'عرض كقائمة' : 'List view',
      emptyMessage: isAr
          ? 'لا توجد ميزات مفعّلة بعد'
          : 'No features enabled yet',
    );
  }
}

// fst:feature:notifications:start
@TypedGoRoute<NotificationsRoute>(path: '/notifications', name: 'notifications')
class NotificationsRoute extends GoRouteData with $NotificationsRoute {
  const NotificationsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const NotificationsScreen();
}
// fst:feature:notifications:end

class ProfileRoute extends GoRouteData with $ProfileRoute {
  const ProfileRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const ProfileScreen();
}

// fst:auth:start
class ChangePasswordRoute extends GoRouteData with $ChangePasswordRoute {
  const ChangePasswordRoute();

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const ChangePasswordScreen();
}
// fst:auth:end

class SystemSettingsRoute extends GoRouteData with $SystemSettingsRoute {
  const SystemSettingsRoute();

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const SystemSettingsScreen();
}

class AppLockSettingsRoute extends GoRouteData with $AppLockSettingsRoute {
  const AppLockSettingsRoute();

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const AppLockSettingsScreen();
}

/// Tracks deep-link targets and splash-screen completion so the redirect can
/// capture cold-start URIs and replay them after auth resolves.
class DeepLinkState extends ChangeNotifier {
  String? pendingRedirect;
  bool _splashCompleted = false;

  bool get splashCompleted => _splashCompleted;
  set splashCompleted(bool value) {
    if (_splashCompleted == value) return;
    _splashCompleted = value;
    notifyListeners();
  }
}

class DeepLinkScope extends InheritedWidget {
  const DeepLinkScope({
    super.key,
    required this.deepLink,
    required super.child,
  });

  final DeepLinkState deepLink;

  static DeepLinkState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<DeepLinkScope>();
    assert(scope != null, 'No DeepLinkScope found in context.');
    return scope!.deepLink;
  }

  @override
  bool updateShouldNotify(DeepLinkScope oldWidget) =>
      deepLink != oldWidget.deepLink;
}

/// Exposes the currently active ObjectBox account ID after DI scope switching
/// has completed, so `AppShell` rebuilds only once the new store is ready.
class AccountScope extends InheritedWidget {
  const AccountScope({
    super.key,
    required this.accountId,
    required super.child,
  });

  final String? accountId;

  static String? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AccountScope>()
        ?.accountId;
  }

  @override
  bool updateShouldNotify(AccountScope oldWidget) =>
      accountId != oldWidget.accountId;
}

/// Development-only path for the interactive UI component showcase.
const String debugUiShowcasePath = '/dev/ui-showcase';

/// Builds the app router and wires auth redirects to [session] status changes.
///
/// [featureRoutes] are the non-shell routes contributed by the feature
/// packages (and auth's login/register). They are mounted alongside the
/// generated shell routes ([$appRoutes]) so adding a feature's screens never
/// edits this file — the feature ships its own route table.
///
/// When [includeDebugRoutes] is true (defaults to [kDebugMode]), mounts
/// [debugUiShowcasePath] for inspecting design tokens and shared UI components.
/// In release/production builds, [kDebugMode] is false so debug routes are
/// never registered.
({GoRouter router, DeepLinkState deepLink}) buildRouterWithDeepLink(
  Session? session, {
  Listenable? refreshListenable,
  DeepLinkState? deepLink,
  String? initialLocation,
  required List<RouteBase> featureRoutes,
  String? loginLocation,
  String? registerLocation,
  List<NavigatorObserver>? observers,
  bool includeDebugRoutes = kDebugMode,
}) {
  final effectiveDeepLink = deepLink ?? DeepLinkState();
  final homeLocation = const HomeRoute().location;
  final splashLocation = const SplashRoute().location;

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    // No initialLocation — GoRouter resolves the platform deep-link URI on
    // cold start and the redirect below captures it before sending the user
    // through splash / auth.
    routes: [
      ...$appRoutes,
      ...featureRoutes,
      if (includeDebugRoutes)
        GoRoute(
          path: debugUiShowcasePath,
          name: 'dev-ui-showcase',
          builder: (context, state) => const AppUiShowcaseScreen(),
        ),
    ],
    observers: observers,
    refreshListenable: refreshListenable ?? session,
    errorBuilder: (context, state) => _UnknownRouteScreen(
      requestedLocation: state.uri.toString(),
      homeLocation: homeLocation,
    ),
    redirect: (context, state) => resolveSplashRedirect(
      status: session?.status,
      location: state.matchedLocation,
      requestedUri: state.uri.toString(),
      deepLink: effectiveDeepLink,
      splashLocation: splashLocation,
      loginLocation: loginLocation,
      registerLocation: registerLocation,
      homeLocation: homeLocation,
    ),
  );

  return (router: router, deepLink: effectiveDeepLink);
}

class _UnknownRouteScreen extends StatelessWidget {
  const _UnknownRouteScreen({
    required this.requestedLocation,
    required this.homeLocation,
  });

  final String requestedLocation;
  final String homeLocation;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      key: const ValueKey('unknown-route-screen'),
      body: SafeArea(
        child: AppErrorView(
          title: l10n.routeNotFoundTitle,
          message: l10n.routeNotFoundMessage(requestedLocation),
          retryLabel: l10n.routeNotFoundHomeAction,
          onRetry: () => context.go(homeLocation),
        ),
      ),
    );
  }
}

/// Resolves the auth/splash redirect for a single navigation.
///
/// Pure decision function behind [buildRouterWithDeepLink]'s `redirect`: given
/// the current session [status], the [location] GoRouter matched, the
/// [requestedUri] the user is trying to reach, and the mutable [deepLink] gate,
/// it returns the location to redirect to, or `null` to allow the navigation.
/// Extracted so the three-phase state machine can be unit-tested without
/// assembling a full [GoRouter] and widget tree.
///
/// Mutates [DeepLinkState.pendingRedirect] to capture a cold-start/deep-link
/// target before splash/auth, then replays it once the user is authenticated.
@visibleForTesting
String? resolveSplashRedirect({
  required SessionStatus? status,
  required String location,
  required String requestedUri,
  required DeepLinkState deepLink,
  required String splashLocation,
  required String homeLocation,
  String? loginLocation,
  String? registerLocation,
}) {
  // ── Phase 1: Before splash completes ──
  // Intercept every navigation until restoreSession and the splash minimum
  // display time complete. The splash screen flips splashCompleted after both
  // gates finish.
  if (!deepLink.splashCompleted) {
    // Already on splash — let it run.
    if (location == splashLocation) return null;
    // Any other location (deep link or default '/') — capture and send
    // through splash first.
    deepLink.pendingRedirect ??= requestedUri;
    return splashLocation;
  }

  // ── No auth pillar (status == null) ──
  // Splash is the only gate: replay any captured deep link, bounce off splash
  // to home, and otherwise allow the navigation.
  if (status == null) {
    final target = deepLink.pendingRedirect;
    if (target != null) {
      deepLink.pendingRedirect = null;
      if (target != requestedUri) return target;
    }
    if (location == splashLocation) return homeLocation;
    return null;
  }

  // ── Phase 2: Unauthenticated ──
  // Splash completed with no session, or user signed out.
  if (status == SessionStatus.unauthenticated) {
    if (location == loginLocation || location == registerLocation) {
      return null;
    }
    deepLink.pendingRedirect ??= requestedUri;
    return loginLocation;
  }

  // ── Phase 3: Authenticated (incl. mid-sign-out) ──
  // A signing-out session still holds a user; let the screen stay put until the
  // op completes and the session settles to unauthenticated.
  if (status == SessionStatus.authenticated) {
    final target = deepLink.pendingRedirect;
    if (target != null) {
      deepLink.pendingRedirect = null;
      if (target != requestedUri) return target;
    }
    // No pending deep link; bounce off splash/login/register to home,
    // unless the user is explicitly adding another account (`?mode=add`).
    final isAddAccount =
        Uri.tryParse(requestedUri)?.queryParameters['mode'] == 'add';
    if (location == splashLocation ||
        (!isAddAccount &&
            (location == loginLocation || location == registerLocation))) {
      return homeLocation;
    }
    // Already on a valid, protected route — allow it.
    return null;
  }

  // SessionStatus.unknown — still restoring/submitting; don't interfere.
  return null;
}
