import 'package:architecture/architecture.dart';
import 'package:feature_home/feature_home.dart';
import 'package:feature_home/src/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../support.dart';

void main() {
  late MockBookmarkStatsReader stats;
  late MockCollectionsReader collections;
  late ActivityNotifier activityNotifier;

  setUp(() {
    stats = MockBookmarkStatsReader();
    collections = MockCollectionsReader();
    activityNotifier = ActivityNotifier();
    when(stats.call).thenAnswer((_) async => const Ok(BookmarkStats()));
    when(collections.call).thenAnswer((_) async => const Ok([]));
    getIt
      ..registerFactory<HomeBloc>(() => HomeBloc(stats, collections))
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

    verify(stats.call).called(1);
    verify(collections.call).called(1);

    activityNotifier.notifyActivityOccurred();
    await tester.pumpAndSettle();

    verify(stats.call).called(1);
    verify(collections.call).called(1);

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

    verify(stats.call).called(3);
    verify(collections.call).called(3);
    clearInteractions(stats);
    clearInteractions(collections);

    activityNotifier.notifyActivityOccurred();
    await tester.pumpAndSettle();

    verifyNever(stats.call);
    verifyNever(collections.call);
  });
}
