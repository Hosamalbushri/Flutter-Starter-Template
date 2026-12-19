import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/runtime_performance_harness.dart';

void main() {
  testWidgets('performance scenario navigation and interactions work', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildRuntimePerformanceHarness());
    await tester.pumpAndSettle();

    final navigationSamples = await exerciseNavigation(tester);
    final interactionSamples = await exerciseInteractions(tester);

    expect(navigationSamples, hasLength(5));
    expect(interactionSamples, hasLength(8));
    expect(tester.takeException(), isNull);
  });
}
