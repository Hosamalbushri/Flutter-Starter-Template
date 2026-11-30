import 'package:feature_activation/feature_activation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  group('activationRoutes', () {
    final paths = activationRoutes
        .whereType<GoRoute>()
        .map((route) => route.path)
        .toList();

    test('contributes the feature route', () {
      expect(paths, [ActivationRoutes.root]);
    });

    test('uses stable route name', () {
      final root = activationRoutes.single as GoRoute;
      expect(root.name, ActivationRoutes.name);
    });
  });
}
