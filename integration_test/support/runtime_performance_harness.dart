import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

Widget buildRuntimePerformanceHarness() {
  return MaterialApp(
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    home: const RuntimePerformanceHome(),
  );
}

Future<List<int>> exerciseNavigation(
  WidgetTester tester, {
  int iterations = 5,
}) async {
  final samples = <int>[];
  for (var iteration = 0; iteration < iterations; iteration++) {
    final openDetails = find.byKey(const ValueKey('open-details'));
    await tester.ensureVisible(openDetails);
    final stopwatch = Stopwatch()..start();
    await tester.tap(openDetails);
    await tester.pumpAndSettle();
    stopwatch.stop();
    samples.add(stopwatch.elapsedMicroseconds);
    expect(
      find.byKey(const ValueKey('details-screen')),
      findsOneWidget,
      reason: 'Details route should be visible in iteration $iteration.',
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(openDetails, findsOneWidget);
  }
  return samples;
}

Future<List<int>> exerciseInteractions(
  WidgetTester tester, {
  int destinationChanges = 8,
}) async {
  final samples = <int>[];
  for (var index = 0; index < destinationChanges; index++) {
    final destination = index.isEven ? 1 : 0;
    final stopwatch = Stopwatch()..start();
    await tester.tap(
      find.byKey(ValueKey('bottomNavigationDestination-$destination')),
    );
    await tester.pump();
    stopwatch.stop();
    samples.add(stopwatch.elapsedMicroseconds);
    expect(find.text('Destination $destination'), findsOneWidget);
  }

  final keyboardField = find.byKey(const ValueKey('keyboard-field'));
  await tester.tap(keyboardField);
  await tester.pump();
  await tester.enterText(keyboardField, 'responsive input');
  await tester.pumpAndSettle();
  expect(find.text('responsive input'), findsOneWidget);

  await tester.tap(find.byKey(const ValueKey('open-dialog')));
  await tester.pumpAndSettle();
  expect(find.text('Performance dialog'), findsOneWidget);
  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();
  expect(find.text('Performance dialog'), findsNothing);

  return samples;
}

class RuntimePerformanceHome extends StatefulWidget {
  const RuntimePerformanceHome({super.key});

  @override
  State<RuntimePerformanceHome> createState() => _RuntimePerformanceHomeState();
}

class _RuntimePerformanceHomeState extends State<RuntimePerformanceHome> {
  var _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AppAdaptiveScaffold(
      destinations: const [
        AppDestination(icon: FontAwesomeIcons.house, label: 'Home'),
        AppDestination(icon: FontAwesomeIcons.gear, label: 'Settings'),
      ],
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() => _selectedIndex = index);
      },
      body: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Destination $_selectedIndex'),
              const SizedBox(height: 16),
              const TextField(
                key: ValueKey('keyboard-field'),
                decoration: InputDecoration(labelText: 'Search'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('open-details'),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const RuntimePerformanceDetails(),
                  ),
                ),
                child: const Text('Open details'),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                key: const ValueKey('open-dialog'),
                onPressed: () => AppConfirmDialog.show(
                  context,
                  title: 'Performance dialog',
                  message: 'Dialog responsiveness measurement.',
                  confirmLabel: 'Confirm',
                  cancelLabel: 'Cancel',
                ),
                child: const Text('Open dialog'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RuntimePerformanceDetails extends StatelessWidget {
  const RuntimePerformanceDetails({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('details-screen'),
      appBar: AppBar(title: const Text('Details')),
      body: const Center(child: Text('Details')),
    );
  }
}
