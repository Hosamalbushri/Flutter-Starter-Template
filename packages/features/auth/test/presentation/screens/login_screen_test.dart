import 'package:architecture/architecture.dart';
import 'package:feature_auth/src/presentation/auth_session.dart';
import 'package:feature_auth/src/presentation/bloc/auth_bloc.dart';
import 'package:feature_auth/src/presentation/bloc/auth_state.dart';
import 'package:feature_auth/src/presentation/screens/login_screen.dart';
import 'package:feature_auth/src/presentation/screens/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:network/network.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../support.dart';

class MockAuthBloc extends Mock implements AuthBloc {}

Widget wrapWithDependencies(AuthBloc bloc) {
  return MaterialApp.router(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => BlocProvider<AuthBloc>.value(
            value: bloc,
            child: const LoginScreen(),
          ),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => BlocProvider<AuthBloc>.value(
            value: bloc,
            child: const RegisterScreen(),
          ),
        ),
      ],
    ),
  );
}

void main() {
  late MockAuthBloc mockBloc;

  setUpAll(() {
    registerFallbackValue(
      const AuthSignInRequested(username: '', password: ''),
    );
  });

  setUp(() {
    mockBloc = MockAuthBloc();
    when(() => mockBloc.isClosed).thenReturn(false);
    when(() => mockBloc.state).thenReturn(const AuthState.initial());
    when(
      () => mockBloc.stream,
    ).thenAnswer((_) => Stream.value(const AuthState.initial()));
    when(() => mockBloc.add(any())).thenReturn(null);
  });

  group('LoginScreen', () {
    testWidgets('renders login form fields', (tester) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Flutter Starter'), findsOneWidget);
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Email Address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Log In'), findsOneWidget);
      expect(find.text('Google'), findsOneWidget);
      expect(find.text('Apple'), findsOneWidget);
      expect(find.text('Create an account'), findsOneWidget);
    });

    testWidgets('system back returns from registration to login', (
      tester,
    ) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      final createAccount = find.widgetWithText(
        TextButton,
        'Create an account',
      );
      await tester.ensureVisible(createAccount);
      await tester.pumpAndSettle();
      await tester.tap(createAccount);
      await tester.pumpAndSettle();

      expect(find.text('Join Flutter Starter'), findsAtLeast(1));

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsOneWidget);
    });

    testWidgets('shows validation errors on empty submit', (tester) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.widgetWithText(FilledButton, 'Log In'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Required'), findsAtLeast(1));
    });

    testWidgets('calls signIn with entered credentials', (tester) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(find.byType(TextFormField).at(0), 'alice');
      await tester.enterText(find.byType(TextFormField).at(1), 'hunter2');
      await tester.tap(find.widgetWithText(FilledButton, 'Log In'));
      await tester.pump(const Duration(milliseconds: 100));

      verify(
        () => mockBloc.add(
          any(
            that: isA<AuthSignInRequested>()
                .having((event) => event.username, 'username', 'alice')
                .having((event) => event.password, 'password', 'hunter2'),
          ),
        ),
      ).called(1);
    });

    testWidgets('does not submit again while already submitting', (
      tester,
    ) async {
      when(() => mockBloc.state).thenReturn(const AuthState.submitting());
      when(
        () => mockBloc.stream,
      ).thenAnswer((_) => Stream.value(const AuthState.submitting()));

      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(find.byType(TextFormField).at(0), 'alice');
      await tester.enterText(find.byType(TextFormField).at(1), 'hunter2');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 100));

      verifyNever(() => mockBloc.add(any()));
    });

    testWidgets('toggles password visibility', (tester) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isTrue,
      );

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();

      expect(find.byTooltip('Hide password'), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isFalse,
      );
    });

    testWidgets('shows unavailable message for forgot password action', (
      tester,
    ) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('Forgot?'));
      await tester.pump();

      expect(
        find.text("Password recovery isn't configured yet."),
        findsOneWidget,
      );
      verifyNever(() => mockBloc.add(any()));
    });

    testWidgets('shows unavailable messages for social actions', (
      tester,
    ) async {
      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      await tester.ensureVisible(find.text('Google'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Google'));
      await tester.pump();

      expect(
        find.text("Social sign-in isn't configured yet."),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 4));
      await tester.ensureVisible(find.text('Apple'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apple'));
      await tester.pump();

      expect(
        find.text("Social sign-in isn't configured yet."),
        findsOneWidget,
      );
      verifyNever(() => mockBloc.add(any()));
    });

    testWidgets('shows CircularProgressIndicator while submitting', (
      tester,
    ) async {
      when(() => mockBloc.state).thenReturn(const AuthState.submitting());
      when(
        () => mockBloc.stream,
      ).thenAnswer((_) => Stream.value(const AuthState.submitting()));

      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows error message on auth failure', (tester) async {
      when(
        () => mockBloc.state,
      ).thenReturn(const AuthState.failure(testFailure));
      when(
        () => mockBloc.stream,
      ).thenAnswer((_) => Stream.value(const AuthState.failure(testFailure)));

      await tester.pumpWidget(wrapWithDependencies(mockBloc));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Something went wrong.'), findsOneWidget);
    });
  });

  group('LoginScreen add-account UI state isolation', () {
    const userA = AuthUser(id: 'user-a', username: 'alice@example.com');

    late MockSignIn signIn;
    late MockRegister register;
    late MockSignOut signOut;
    late MockRestoreSession restore;
    late MockExpireSession expire;
    late MockAnalyticsService analytics;
    late MockAuthRepository repo;
    late SessionTerminationNotifier termination;
    late AuthBloc realBloc;
    late AuthSession session;

    setUp(() {
      signIn = MockSignIn();
      register = MockRegister();
      signOut = MockSignOut();
      restore = MockRestoreSession();
      expire = MockExpireSession();
      analytics = MockAnalyticsService();
      repo = MockAuthRepository();
      termination = SessionTerminationNotifier();
      stubAnalyticsService(analytics);
      when(() => repo.accounts).thenReturn([userA]);

      realBloc = AuthBloc(
        signIn: signIn,
        register: register,
        signOut: signOut,
        restoreSession: restore,
        expireSession: expire,
        analytics: analytics,
        repository: repo,
      );
      session = AuthSession(realBloc, termination);
    });

    tearDown(() async {
      session.dispose();
      await realBloc.close();
    });

    Future<GoRouter> pumpAddAccountApp(WidgetTester tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.push('/login?mode=add'),
                  child: const Text('Add Account'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/login',
            builder: (context, state) => LoginScreen(
              isAddAccount: state.uri.queryParameters['mode'] == 'add',
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: realBloc,
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      return router;
    }

    testWidgets(
      'failed add-account shows error, leaving and reopening clears it, '
      'active account stays authenticated, and new failure shows new error',
      (tester) async {
        // Authenticate Account A first.
        when(
          () => signIn((username: 'alice@example.com', password: 'secret')),
        ).thenAnswer((_) async => const Ok(userA));
        await tester.runAsync(() async {
          realBloc.add(
            const AuthSignInRequested(
              username: 'alice@example.com',
              password: 'secret',
            ),
          );
          final firstState = await realBloc.stream
              .firstWhere((s) => s is AuthAuthenticated || s is AuthFailure)
              .timeout(const Duration(seconds: 2));
          expect(firstState, const AuthState.authenticated(userA));
        });
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);

        // Stub first failed add-account attempt (invalid credentials).
        when(
          () => signIn((username: 'bob@example.com', password: 'wrong')),
        ).thenAnswer(
          (_) async => const Err(InvalidCredentialsFailure('Bad password')),
        );
        // Stub second failed add-account attempt (network / unknown failure).
        when(
          () => signIn((username: 'bob@example.com', password: 'offline')),
        ).thenAnswer((_) async => const Err(UnknownFailure('Network error')));

        await pumpAddAccountApp(tester);

        // 1. Open /login?mode=add.
        await tester.tap(find.text('Add Account'));
        await tester.pumpAndSettle();
        expect(find.text('Welcome Back'), findsOneWidget);

        // 2. Submit failing credentials for Account B.
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'bob@example.com',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
        final logInButton = find.widgetWithText(FilledButton, 'Log In');
        await tester.ensureVisible(logInButton);
        await tester.pumpAndSettle();
        await tester.tap(logInButton);
        await tester.runAsync(
          () => realBloc.stream.firstWhere((s) => s is AuthFailure),
        );
        await tester.pumpAndSettle();

        // Error is displayed, while Account A remains authenticated.
        expect(
          realBloc.state,
          const AuthState.failure(
            InvalidCredentialsFailure('Bad password'),
            activeUser: userA,
          ),
        );
        expect(
          find.text('Please enter a username and password.'),
          findsOneWidget,
        );
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);

        // 3. Leave the add-account screen via back button.
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Add Account'), findsOneWidget);
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);

        // 4. Reopen /login?mode=add -> previous error must NOT be shown.
        await tester.tap(find.text('Add Account'));
        await tester.pumpAndSettle();
        expect(find.text('Welcome Back'), findsOneWidget);
        expect(
          find.text('Please enter a username and password.'),
          findsNothing,
        );
        expect(find.text('Something went wrong.'), findsNothing);
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);

        // 5. Submit a new failing attempt -> displays the new error.
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'bob@example.com',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'offline');
        await tester.ensureVisible(logInButton);
        await tester.pumpAndSettle();
        await tester.tap(logInButton);
        await tester.runAsync(
          () => realBloc.stream.firstWhere((s) => s is AuthFailure),
        );
        await tester.pumpAndSettle();

        expect(find.text('Something went wrong.'), findsOneWidget);
        expect(
          find.text('Please enter a username and password.'),
          findsNothing,
        );
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'validation failure and repeated visits on add-account keep Account A '
      'authenticated and show no stale error',
      (tester) async {
        when(
          () => signIn((username: 'alice@example.com', password: 'secret')),
        ).thenAnswer((_) async => const Ok(userA));
        await tester.runAsync(() async {
          realBloc.add(
            const AuthSignInRequested(
              username: 'alice@example.com',
              password: 'secret',
            ),
          );
          await realBloc.stream.firstWhere((s) => s is AuthAuthenticated);
        });

        when(
          () => signIn((username: 'bob@example.com', password: 'wrong')),
        ).thenAnswer(
          (_) async => const Err(InvalidCredentialsFailure('Bad password')),
        );

        await pumpAddAccountApp(tester);

        // Open add-account and trigger validation failure (empty fields).
        await tester.tap(find.text('Add Account'));
        await tester.pumpAndSettle();
        final logInButton = find.widgetWithText(FilledButton, 'Log In');
        await tester.ensureVisible(logInButton);
        await tester.pumpAndSettle();
        await tester.tap(logInButton);
        await tester.pumpAndSettle();

        expect(find.text('Required'), findsAtLeast(1));
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);
        verifyNever(
          () => signIn((username: 'bob@example.com', password: 'wrong')),
        );

        // Submit failing credentials, then cancel via back button.
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'bob@example.com',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
        await tester.ensureVisible(logInButton);
        await tester.pumpAndSettle();
        await tester.tap(logInButton);
        await tester.runAsync(
          () => realBloc.stream.firstWhere((s) => s is AuthFailure),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Please enter a username and password.'),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();

        // Repeated visits: open -> back -> open -> no stale error.
        await tester.tap(find.text('Add Account'));
        await tester.pumpAndSettle();
        expect(
          find.text('Please enter a username and password.'),
          findsNothing,
        );

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Account'));
        await tester.pumpAndSettle();
        expect(
          find.text('Please enter a username and password.'),
          findsNothing,
        );
        expect(session.currentUser, userA);
        expect(session.status, SessionStatus.authenticated);
      },
    );

    testWidgets(
      'normal login failure when unauthenticated displays error and stays '
      'unauthenticated',
      (tester) async {
        when(
          () => signIn((username: 'alice@example.com', password: 'wrong')),
        ).thenAnswer(
          (_) async => const Err(InvalidCredentialsFailure('Bad password')),
        );

        await tester.pumpWidget(
          BlocProvider<AuthBloc>.value(
            value: realBloc,
            child: MaterialApp.router(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: GoRouter(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (context, state) => const LoginScreen(),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'alice@example.com',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
        final logInButton = find.widgetWithText(FilledButton, 'Log In');
        await tester.ensureVisible(logInButton);
        await tester.pumpAndSettle();
        await tester.tap(logInButton);
        await tester.runAsync(
          () => realBloc.stream.firstWhere((s) => s is AuthFailure),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Please enter a username and password.'),
          findsOneWidget,
        );
        expect(session.currentUser, isNull);
        expect(session.status, SessionStatus.unauthenticated);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
