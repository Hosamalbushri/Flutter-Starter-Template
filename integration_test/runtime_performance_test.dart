import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/runtime_performance_harness.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('records navigation and interaction frame timings', (
    tester,
  ) async {
    await tester.pumpWidget(buildRuntimePerformanceHarness());
    await tester.pumpAndSettle();

    late List<int> routeBuildSamples;
    await binding.watchPerformance(() async {
      routeBuildSamples = await exerciseNavigation(tester);
    }, reportKey: 'navigation_frames');

    late List<int> interactionSamples;
    await binding.watchPerformance(() async {
      interactionSamples = await exerciseInteractions(tester);
    }, reportKey: 'interaction_frames');

    binding.reportData ??= <String, dynamic>{};
    binding.reportData!['latency_microseconds'] = {
      'route_first_build': _summary(routeBuildSamples),
      'destination_feedback': _summary(interactionSamples),
    };
  });
}

Map<String, num> _summary(List<int> samples) {
  final sorted = [...samples]..sort();
  final total = samples.fold<int>(0, (sum, value) => sum + value);
  return {
    'samples': samples.length,
    'min': sorted.first,
    'median': sorted[sorted.length ~/ 2],
    'max': sorted.last,
    'average': total / samples.length,
  };
}
