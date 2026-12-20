import 'package:go_router/go_router.dart';

import 'screens/activation_screen.dart';

/// Canonical navigation paths owned by the activation feature.
abstract final class ActivationRoutes {
  /// Stable GoRouter name for the feature root.
  static const name = 'feature-activation';

  /// The activation & subscription screen.
  static const root = '/activation';
}

/// The activation feature's routes, mounted by the host app.
List<RouteBase> get activationRoutes => [
  GoRoute(
    name: ActivationRoutes.name,
    path: ActivationRoutes.root,
    builder: (context, state) => const ActivationScreen(),
  ),
];
