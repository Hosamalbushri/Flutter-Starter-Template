import 'package:go_router/go_router.dart';

import 'screens/login_screen.dart';
import 'screens/register_screen.dart';

/// Canonical navigation paths owned by the auth feature.
///
/// The feature owns these paths and does not depend on the app shell. Login
/// pushes registration so Android/system back returns to login; direct links
/// and the registration screen's explicit actions fall back to `go`.
abstract final class AuthRoutes {
  /// The login screen (pass `?mode=add` to add another account while signed in).
  static const login = '/login';

  /// Path to open login in add-account mode.
  static const addAccount = '/login?mode=add';

  /// The registration screen.
  static const register = '/register';

  /// Path to open registration in add-account mode.
  static const addAccountRegister = '/register?mode=add';

  /// The change-password screen (nested under the profile tab, mounted by the
  /// app shell because it lives inside the profile branch).
  static const changePassword = '/profile/change-password';
}

/// The auth feature's unauthenticated routes, mounted by the host app.
///
/// `changePassword` is not listed here: it is nested under the app shell's
/// profile tab, so the shell mounts it directly.
List<RouteBase> get authRoutes => [
  GoRoute(
    path: AuthRoutes.login,
    builder: (context, state) => LoginScreen(
      isAddAccount: state.uri.queryParameters['mode'] == 'add',
    ),
  ),
  GoRoute(
    path: AuthRoutes.register,
    builder: (context, state) => RegisterScreen(
      isAddAccount: state.uri.queryParameters['mode'] == 'add',
    ),
  ),
];
