import 'package:app_ui/app_ui.dart';
import 'package:feature_home/feature_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';

void main() {
  testWidgets('HomeBody adapts across compact and wide viewports', (
    tester,
  ) async {
    for (final width in [360.0, 840.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HomeBody(
            widgets: [
              HomeWidgetEntry(
                id: 'quick_action',
                slot: HomeWidgetSlot.quickActions,
                builder: (_) => const Chip(label: Text('Quick')),
              ),
              HomeWidgetEntry(
                id: 'main_card',
                slot: HomeWidgetSlot.body,
                builder: (_) => const Card(child: Text('Injected Card')),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomeBody), findsOneWidget, reason: 'width $width');
      expect(find.text('Quick'), findsOneWidget);
      expect(find.text('Injected Card'), findsOneWidget);
    }
    await tester.binding.setSurfaceSize(null);
  });
}
