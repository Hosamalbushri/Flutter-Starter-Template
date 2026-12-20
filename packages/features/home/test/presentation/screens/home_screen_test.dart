import 'package:app_ui/app_ui.dart';
import 'package:feature_home/feature_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';

void main() {
  testWidgets('renders empty state when no feature widgets are injected', (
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

    expect(find.byType(AppEmptyView), findsOneWidget);
  });

  testWidgets('renders injected feature widgets sorted by slot and order', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(
          widgets: [
            HomeWidgetEntry(
              id: 'second_body',
              order: 20,
              builder: (_) => const Text('Body Second'),
            ),
            HomeWidgetEntry(
              id: 'first_body',
              order: 10,
              builder: (_) => const Text('Body First'),
            ),
            HomeWidgetEntry(
              id: 'hidden_item',
              isVisible: (_) => false,
              builder: (_) => const Text('Hidden'),
            ),
            HomeWidgetEntry(
              id: 'top_banner',
              slot: HomeWidgetSlot.topBanner,
              builder: (_) => const Text('Top Banner'),
            ),
            HomeWidgetEntry(
              id: 'top_action',
              slot: HomeWidgetSlot.appBarAction,
              builder: (_) => IconButton(
                key: const ValueKey('injected-appbar-action'),
                onPressed: () {},
                icon: const Icon(Icons.notifications_none),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppEmptyView), findsNothing);
    expect(
      find.byKey(const ValueKey('injected-appbar-action')),
      findsOneWidget,
    );
    expect(find.text('Top Banner'), findsOneWidget);
    expect(find.text('Body First'), findsOneWidget);
    expect(find.text('Body Second'), findsOneWidget);
    expect(find.text('Hidden'), findsNothing);

    final bannerY = tester.getTopLeft(find.text('Top Banner')).dy;
    final firstY = tester.getTopLeft(find.text('Body First')).dy;
    final secondY = tester.getTopLeft(find.text('Body Second')).dy;
    expect(bannerY, lessThan(firstY));
    expect(firstY, lessThan(secondY));
  });
}
