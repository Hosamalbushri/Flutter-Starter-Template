import 'package:app_ui/app_ui.dart';
import 'package:feature_home/feature_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter_template/app/di/injection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_contracts/shared_contracts.dart';

import 'support/e2e_app.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(E2eApp.bootstrap);

  testWidgets('certifies real app navigation and interaction performance', (
    tester,
  ) async {
    final runId = DateTime.now().millisecondsSinceEpoch;
    await _registerFreshAccount(
      tester,
      email: 'phase07b+$runId@example.com',
      password: 'TestPass123',
    );
    await _createCollection(tester, 'Performance Collection $runId');

    final samples = <_InteractionSample>[];
    await binding.watchPerformance(() async {
      for (var iteration = 0; iteration < 8; iteration++) {
        samples.add(
          await _measureDestination(
            tester,
            name: 'Home→Bookmarks',
            tooltip: 'Bookmarks',
            title: 'Bookmarks',
          ),
        );
        samples.add(await _measureHome(tester, from: 'Bookmarks'));

        samples.add(
          await _measureCollections(tester),
        );

        samples.add(
          await _measureDestination(
            tester,
            name: 'Home→Notifications',
            tooltip: 'Notifications',
            title: 'Notifications',
            usefulContent: find.text('Your activity'),
          ),
        );
        samples.add(await _measureHome(tester, from: 'Notifications'));

        samples.add(
          await _measureDestination(
            tester,
            name: 'Home→Profile',
            tooltip: 'Profile',
            title: 'Profile',
            usefulContent: find.text('Appearance'),
          ),
        );
        samples.add(await _measureHome(tester, from: 'Profile'));
      }
    }, reportKey: 'real_app_navigation_frames');

    final modalSamples = <_ModalSample>[];
    await binding.watchPerformance(() async {
      for (var iteration = 0; iteration < 8; iteration++) {
        modalSamples.add(await _measureExitDialog(tester));
      }
      modalSamples.add(await _measureKeyboard(tester));
      modalSamples.add(await _measureImportSheet(tester));
    }, reportKey: 'real_app_modal_frames');

    final activityResult = await _verifyActivityNotifier(tester);

    binding.reportData ??= <String, dynamic>{};
    binding.reportData!['real_app_latency_microseconds'] = {
      for (final entry in _groupInteractions(samples).entries)
        entry.key: {
          'sample_count': entry.value.length,
          'tap_to_feedback': _summary(
            entry.value.map((sample) => sample.feedbackUs).toList(),
          ),
          'tap_to_navigation': _summary(
            entry.value.map((sample) => sample.navigationUs).toList(),
          ),
          'first_useful_content': _summary(
            entry.value.map((sample) => sample.usefulContentUs).toList(),
          ),
        },
    };
    binding.reportData!['modal_latency_microseconds'] = {
      for (final entry in _groupModals(modalSamples).entries)
        entry.key: _summary(entry.value.map((sample) => sample.us).toList()),
    };
    binding.reportData!['activity_notifier'] = activityResult;
  });
}

Future<void> _registerFreshAccount(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await E2eApp.waitForLoginScreen(tester);
  await tester.tap(find.text('Create an account'));
  await tester.pumpAndSettle();
  await E2eApp.pumpUntil(tester, find.text('Join Flutter Starter'));
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  await tester.tap(find.text('Join Flutter Starter').last);
  await E2eApp.settle(tester);
  await tester.pumpAndSettle();
  await _waitForTitle(tester, 'Home');
}

Future<void> _createCollection(WidgetTester tester, String name) async {
  await E2eApp.pumpUntil(tester, find.text('Create collection'));
  await tester.tap(find.text('Create collection').first);
  await tester.pumpAndSettle();
  await E2eApp.pumpUntil(tester, find.text('Name'));
  await tester.enterText(find.byType(TextFormField).first, name);
  await tester.tap(find.text('Save'));
  await E2eApp.settle(tester);
  await tester.pumpAndSettle();
  await _waitForTitle(tester, 'Home');
  await E2eApp.pumpUntil(tester, find.text('View all'), maxTries: 150);
  expect(find.text('View all'), findsWidgets);
}

Future<_InteractionSample> _measureDestination(
  WidgetTester tester, {
  required String name,
  required String tooltip,
  required String title,
  Finder? usefulContent,
}) async {
  final stopwatch = Stopwatch()..start();
  await tester.tap(find.byTooltip(tooltip));
  await tester.pump();
  final feedbackUs = stopwatch.elapsedMicroseconds;
  await _waitForTitle(tester, title);
  final navigationUs = stopwatch.elapsedMicroseconds;
  await _waitForUsefulContent(tester, usefulContent);
  stopwatch.stop();
  return _InteractionSample(
    name: name,
    feedbackUs: feedbackUs,
    navigationUs: navigationUs,
    usefulContentUs: stopwatch.elapsedMicroseconds,
  );
}

Future<_InteractionSample> _measureHome(
  WidgetTester tester, {
  required String from,
}) {
  return _measureDestination(
    tester,
    name: '$from→Home',
    tooltip: 'Home',
    title: 'Home',
    usefulContent: find.text('View all'),
  );
}

Future<_InteractionSample> _measureCollections(WidgetTester tester) async {
  final stopwatch = Stopwatch()..start();
  await tester.tap(find.text('View all').first);
  await tester.pump();
  final feedbackUs = stopwatch.elapsedMicroseconds;
  await _waitForTitle(tester, 'Collections');
  final navigationUs = stopwatch.elapsedMicroseconds;
  await _waitForUsefulContent(tester, null);
  stopwatch.stop();
  final usefulContentUs = stopwatch.elapsedMicroseconds;

  await tester.pageBack();
  await tester.pumpAndSettle();
  await _waitForTitle(tester, 'Home');

  return _InteractionSample(
    name: 'Home→Collections',
    feedbackUs: feedbackUs,
    navigationUs: navigationUs,
    usefulContentUs: usefulContentUs,
  );
}

Future<_ModalSample> _measureExitDialog(WidgetTester tester) async {
  final stopwatch = Stopwatch()..start();
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(find.text('Exit app?'), findsOneWidget);
  stopwatch.stop();
  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();
  return _ModalSample('Exit dialog', stopwatch.elapsedMicroseconds);
}

Future<_ModalSample> _measureKeyboard(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Add bookmark'));
  await tester.pumpAndSettle();
  await E2eApp.pumpUntil(tester, find.byType(TextFormField));
  final stopwatch = Stopwatch()..start();
  await tester.tap(find.byType(TextFormField).first);
  await tester.pumpAndSettle();
  stopwatch.stop();
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tester.pageBack();
  await tester.pumpAndSettle();
  await _waitForTitle(tester, 'Home');
  return _ModalSample('Keyboard', stopwatch.elapsedMicroseconds);
}

Future<_ModalSample> _measureImportSheet(WidgetTester tester) async {
  await tester.tap(find.text('View all').first);
  await tester.pumpAndSettle();
  await _waitForTitle(tester, 'Collections');
  final stopwatch = Stopwatch()..start();
  await tester.tap(find.byTooltip('Import Collections'));
  await tester.pumpAndSettle();
  expect(find.text('Import Collections'), findsWidgets);
  stopwatch.stop();
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tester.pageBack();
  await tester.pumpAndSettle();
  await _waitForTitle(tester, 'Home');
  return _ModalSample('Import bottom sheet', stopwatch.elapsedMicroseconds);
}

Future<Map<String, Object>> _verifyActivityNotifier(
  WidgetTester tester,
) async {
  final homeTitle = _titleFinder('Home');
  final bloc = tester.element(homeTitle).read<HomeBloc>();
  var loadingTransitions = 0;
  final subscription = bloc.stream.listen((state) {
    if (state.isLoading) loadingTransitions++;
  });
  getIt<ActivityNotifier>().notifyActivityOccurred();
  await E2eApp.settle(tester);
  for (var i = 0; i < 100 && bloc.state.isLoading; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  await subscription.cancel();
  expect(loadingTransitions, 1);
  return {
    'events_emitted': 1,
    'home_loading_transitions': loadingTransitions,
    'home_bloc_closed': bloc.isClosed,
  };
}

Finder _titleFinder(String title) => find.descendant(
  of: find.byType(AppBar),
  matching: find.text(title),
);

Future<void> _waitForTitle(WidgetTester tester, String title) async {
  final finder = _titleFinder(title);
  await E2eApp.pumpUntil(
    tester,
    finder,
    interval: const Duration(milliseconds: 16),
  );
  expect(finder, findsOneWidget);
}

Future<void> _waitForUsefulContent(
  WidgetTester tester,
  Finder? usefulContent,
) async {
  for (var i = 0; i < 150; i++) {
    final usefulVisible =
        usefulContent == null || usefulContent.evaluate().isNotEmpty;
    if (usefulVisible && find.byType(AppLoading).evaluate().isEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
  fail(
    'Useful content did not become available within the measurement window.',
  );
}

Map<String, List<_InteractionSample>> _groupInteractions(
  List<_InteractionSample> samples,
) {
  final grouped = <String, List<_InteractionSample>>{};
  for (final sample in samples) {
    grouped.putIfAbsent(sample.name, () => []).add(sample);
  }
  return grouped;
}

Map<String, List<_ModalSample>> _groupModals(List<_ModalSample> samples) {
  final grouped = <String, List<_ModalSample>>{};
  for (final sample in samples) {
    grouped.putIfAbsent(sample.name, () => []).add(sample);
  }
  return grouped;
}

Map<String, num> _summary(List<int> samples) {
  final sorted = [...samples]..sort();
  return {
    'samples': sorted.length,
    'p50': _percentile(sorted, 0.50),
    'p95': _percentile(sorted, 0.95),
    'min': sorted.first,
    'max': sorted.last,
  };
}

int _percentile(List<int> sorted, double percentile) {
  final index = ((sorted.length - 1) * percentile).ceil();
  return sorted[index];
}

class _InteractionSample {
  const _InteractionSample({
    required this.name,
    required this.feedbackUs,
    required this.navigationUs,
    required this.usefulContentUs,
  });

  final String name;
  final int feedbackUs;
  final int navigationUs;
  final int usefulContentUs;
}

class _ModalSample {
  const _ModalSample(this.name, this.us);

  final String name;
  final int us;
}
