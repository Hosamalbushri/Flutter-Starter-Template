import 'package:architecture/architecture.dart';
import 'package:feature_home/feature_home.dart';
import 'package:feature_home/src/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../support.dart';

void main() {
  late MockDashboardDataReader dashboardReader;
  late ActivityNotifier activityNotifier;

  setUp(() {
    dashboardReader = MockDashboardDataReader();
    activityNotifier = ActivityNotifier();
    when(
      dashboardReader.call,
    ).thenAnswer((_) async => const Ok(DashboardStats()));
    getIt
      ..registerFactory<HomeBloc>(() => HomeBloc(dashboardReader))
      ..registerSingleton<ActivityNotifier>(activityNotifier);
  });

  tearDown(() async {
    activityNotifier.dispose();
    await getIt.reset();
  });

  testWidgets('reloads retained dashboard state after an activity event', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    verify(dashboardReader.call).called(1);

    activityNotifier.notifyActivityOccurred();
    await tester.pumpAndSettle();

    verify(dashboardReader.call).called(1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('disposes activity subscriptions across repeated lifecycles', (
    tester,
  ) async {
    for (var lifecycle = 0; lifecycle < 3; lifecycle++) {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }

    verify(dashboardReader.call).called(3);
    clearInteractions(dashboardReader);

    activityNotifier.notifyActivityOccurred();
    await tester.pumpAndSettle();

    verifyNever(dashboardReader.call);
  });
}
