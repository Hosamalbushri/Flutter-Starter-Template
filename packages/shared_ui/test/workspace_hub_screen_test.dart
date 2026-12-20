import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  testWidgets(
    'WorkspaceHubScreen renders home-style cards, live badge, and opens content without tabs',
    (tester) async {
      final badge = ValueNotifier<int>(3);
      addTearDown(badge.dispose);
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceHubScreen(
            title: 'Workspace',
            emptyMessage: 'Empty',
            entries: [
              FeatureHubEntry(
                id: 'bookmarks',
                icon: Icons.bookmarks_outlined,
                titleBuilder: (_) => 'Bookmarks',
                subtitleBuilder: (_) => 'Saved links',
                badgeCount: badge,
                onTap: (_) => tapped = true,
                order: 10,
              ),
              FeatureHubEntry(
                id: 'scanner',
                icon: Icons.qr_code_2_rounded,
                titleBuilder: (_) => 'QR Studio',
                contentBuilder: (_) =>
                    const Scaffold(body: Center(child: Text('Scanner UI'))),
                order: 20,
              ),
            ],
          ),
        ),
      );

      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Bookmarks'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      badge.value = 7;
      await tester.pump();
      expect(find.text('7'), findsOneWidget);

      await tester.tap(find.text('Bookmarks'));
      await tester.pump();
      expect(tapped, isTrue);

      await tester.tap(find.text('QR Studio'));
      await tester.pumpAndSettle();
      expect(find.text('Scanner UI'), findsOneWidget);
    },
  );

  testWidgets(
    'WorkspaceHubScreen toggles between grid and list view modes',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceHubScreen(
            title: 'Workspace',
            emptyMessage: 'Empty',
            gridViewTooltip: 'Grid view',
            listViewTooltip: 'List view',
            entries: [
              FeatureHubEntry(
                id: 'bookmarks',
                icon: Icons.bookmarks_outlined,
                titleBuilder: (_) => 'Bookmarks',
                subtitleBuilder: (_) => 'Saved links',
                onTap: (_) {},
                order: 10,
              ),
              FeatureHubEntry(
                id: 'scanner',
                icon: Icons.qr_code_2_rounded,
                titleBuilder: (_) => 'QR Studio',
                onTap: (_) {},
                order: 20,
              ),
            ],
          ),
        ),
      );

      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
      expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsNothing);

      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();

      expect(find.byType(ListView), findsOneWidget);
      expect(find.byType(GridView), findsNothing);

      await tester.tap(find.byTooltip('Grid view'));
      await tester.pumpAndSettle();

      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
      expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsNothing);
    },
  );

  testWidgets(
    'WorkspaceHubScreen renders hero banner and top-bar search with reset',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceHubScreen(
            title: 'Workspace',
            emptyMessage: 'Empty',
            heroTitle: 'Services Hub',
            heroSubtitle: 'All tools in one place',
            searchHint: 'Search services...',
            entries: [
              FeatureHubEntry(
                id: 'bookmarks',
                icon: Icons.bookmarks_outlined,
                titleBuilder: (_) => 'Bookmarks',
                subtitleBuilder: (_) => 'Saved links',
                onTap: (_) {},
                order: 10,
              ),
              FeatureHubEntry(
                id: 'scanner',
                icon: Icons.qr_code_2_rounded,
                titleBuilder: (_) => 'QR Studio',
                onTap: (_) {},
                order: 20,
              ),
            ],
          ),
        ),
      );

      expect(find.text('Services Hub'), findsOneWidget);
      expect(find.text('All tools in one place'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);

      // Top-bar search filters entries and shows reset on no match.
      await tester.tap(find.byIcon(Icons.search_rounded));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'nonexistent');
      await tester.pump();
      expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
      expect(find.text('All'), findsOneWidget);

      await tester.tap(find.text('All'));
      await tester.pump();
      expect(find.text('Bookmarks'), findsOneWidget);
      expect(find.text('QR Studio'), findsOneWidget);
    },
  );
}
