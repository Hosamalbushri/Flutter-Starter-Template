// fst:feature:notifications:start
import 'package:app_ui/app_ui.dart';
import 'package:feature_notifications/feature_notifications.dart';
// fst:feature:notifications:end
import 'package:flutter/material.dart';
// fst:feature:notifications:start
import 'package:flutter_bloc/flutter_bloc.dart';
// fst:feature:notifications:end
import 'package:flutter_starter_template/app/di/injection.dart';
import 'package:flutter_starter_template/app/widgets/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

// fst:feature:notifications:start
import '../test_utils.dart';
// fst:feature:notifications:end

void main() {
  // fst:feature:notifications:start
  late MockNotificationsBloc notificationsBloc;
  // fst:feature:notifications:end

  setUp(() async {
    await getIt.reset();
    // fst:feature:notifications:start
    notificationsBloc = MockNotificationsBloc();
    when(
      () => notificationsBloc.state,
    ).thenReturn(const NotificationsState());
    when(
      () => notificationsBloc.stream,
    ).thenAnswer((_) => const Stream.empty());
    getIt.registerSingleton<NotificationsBloc>(notificationsBloc);
    // fst:feature:notifications:end
  });

  tearDown(() async => getIt.reset());

  testWidgets(
    'branch stacks survive switching and compact-to-rail resizing',
    (tester) async {
      var exitCalls = 0;
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) => AppShell(
              navigationShell: navigationShell,
              exitApplication: () async => exitCalls++,
            ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (context, state) => _screen(
                      'home-root',
                      action: () => context.push('/details'),
                    ),
                    routes: [
                      GoRoute(
                        path: 'details',
                        builder: (context, state) => _screen('home-details'),
                      ),
                    ],
                  ),
                ],
              ),
              // fst:feature:bookmarks:start
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/bookmarks',
                    builder: (context, state) => _screen('bookmarks-root'),
                  ),
                ],
              ),
              // fst:feature:bookmarks:end
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/profile',
                    builder: (context, state) => _screen('profile-root'),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      Widget app = MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      );
      // fst:feature:notifications:start
      app = BlocProvider<NotificationsBloc>.value(
        value: notificationsBloc,
        child: app,
      );
      // fst:feature:notifications:end
      await tester.pumpWidget(
        app,
      );
      await tester.pumpAndSettle();

      expect(find.text('home-root'), findsOneWidget);
      await tester.tap(find.text('open-details'));
      await tester.pumpAndSettle();
      expect(find.text('home-details'), findsOneWidget);

      // fst:feature:bookmarks:start
      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('bookmarks-root'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-0')),
      );
      await tester.pumpAndSettle();
      expect(find.text('home-details'), findsOneWidget);
      // fst:feature:bookmarks:end

      tester.view.physicalSize = const Size(840, 900);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('home-details'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('home-root'), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      // fst:feature:bookmarks:start
      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('bookmarks-root'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Exit app?'), findsOneWidget);
      expect(exitCalls, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(exitCalls, 0);
      expect(find.text('bookmarks-root'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-0')),
      );
      await tester.pumpAndSettle();
      expect(find.text('home-root'), findsOneWidget);
      // fst:feature:bookmarks:end

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Exit app?'), findsOneWidget);
      expect(exitCalls, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(exitCalls, 0);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
      expect(exitCalls, 1);
    },
  );

  testWidgets(
    'hides bottom navigation bar when hideBottomNavigation is true or subpage uses root navigator',
    (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final rootKey = GlobalKey<NavigatorState>();
      var exitCalls = 0;
      final router = GoRouter(
        navigatorKey: rootKey,
        initialLocation: '/profile',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) => AppShell(
              navigationShell: navigationShell,
              exitApplication: () async => exitCalls++,
              hideBottomNavigation: state.uri.path != '/' &&
                  state.uri.path != '/bookmarks' &&
                  state.uri.path != '/profile',
            ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (context, state) => _screen('home-root'),
                  ),
                ],
              ),
              // fst:feature:bookmarks:start
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/bookmarks',
                    builder: (context, state) => _screen('bookmarks-root'),
                  ),
                ],
              ),
              // fst:feature:bookmarks:end
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/profile',
                    builder: (context, state) => _screen(
                      'profile-root',
                      action: () => context.push('/profile/system-settings'),
                    ),
                    routes: [
                      GoRoute(
                        path: 'system-settings',
                        parentNavigatorKey: rootKey,
                        builder: (context, state) =>
                            _screen('system-settings'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      Widget app = MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      );
      // fst:feature:notifications:start
      app = BlocProvider<NotificationsBloc>.value(
        value: notificationsBloc,
        child: app,
      );
      // fst:feature:notifications:end
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      expect(find.text('profile-root'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('bottomNavigationDestination-0')),
        findsOneWidget,
      );

      await tester.tap(find.text('open-details'));
      await tester.pumpAndSettle();
      expect(find.text('system-settings'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('bottomNavigationDestination-0')),
        findsNothing,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('profile-root'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('bottomNavigationDestination-0')),
        findsOneWidget,
      );

      // Pressing back again from profile-root after popping system-settings
      // must show the exit confirmation dialog.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Exit app?'), findsOneWidget);
      expect(exitCalls, 0);
      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
      expect(exitCalls, 1);
    },
  );

  testWidgets(
    'AppTabRefreshScope emits selected tab when shell destinations are tapped',
    (tester) async {
      final emittedTabs = <AppShellTab>[];
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) => AppShell(
              navigationShell: navigationShell,
            ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (context, state) => _TabListenerScreen(
                      label: 'home-root',
                      onTab: emittedTabs.add,
                    ),
                  ),
                ],
              ),
              // fst:feature:bookmarks:start
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/bookmarks',
                    builder: (context, state) => _screen('bookmarks-root'),
                  ),
                ],
              ),
              // fst:feature:bookmarks:end
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/profile',
                    builder: (context, state) => _screen('profile-root'),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      Widget app = MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      );
      // fst:feature:notifications:start
      app = BlocProvider<NotificationsBloc>.value(
        value: notificationsBloc,
        child: app,
      );
      // fst:feature:notifications:end
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-2')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('bottomNavigationDestination-0')),
      );
      await tester.pumpAndSettle();

      expect(emittedTabs, const [
        AppShellTab.bookmarks,
        AppShellTab.profile,
        AppShellTab.home,
      ]);
    },
  );
}

class _TabListenerScreen extends StatefulWidget {
  const _TabListenerScreen({
    required this.label,
    required this.onTab,
  });

  final String label;
  final ValueChanged<AppShellTab> onTab;

  @override
  State<_TabListenerScreen> createState() => _TabListenerScreenState();
}

class _TabListenerScreenState extends State<_TabListenerScreen> {
  @override
  void initState() {
    super.initState();
    AppTabRefreshScope.maybeOf(context)?.listen(widget.onTab);
  }

  @override
  Widget build(BuildContext context) => _screen(widget.label);
}

Widget _screen(String label, {VoidCallback? action}) {
  return Scaffold(
    body: Center(
      child: action == null
          ? Text(label)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label),
                FilledButton(
                  onPressed: action,
                  child: const Text('open-details'),
                ),
              ],
            ),
    ),
  );
}
