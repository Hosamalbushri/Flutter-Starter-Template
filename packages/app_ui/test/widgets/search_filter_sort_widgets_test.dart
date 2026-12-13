import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

enum _TestFilter { all, matched, shortage }

enum _TestSort { name, discrepancies }

const _filterItems = <AppFilterItem<_TestFilter>>[
  AppFilterItem(
    value: _TestFilter.all,
    label: 'All Items',
    count: 12,
    icon: FontAwesomeIcons.layerGroup,
  ),
  AppFilterItem(
    value: _TestFilter.matched,
    label: 'Matched Counted Items',
    count: 0,
    icon: FontAwesomeIcons.check,
  ),
  AppFilterItem(
    value: _TestFilter.shortage,
    label: 'Shortage Variance Items',
    accentColor: Colors.red,
  ),
];

const _arabicFilterItems = <AppFilterItem<_TestFilter>>[
  AppFilterItem(
    value: _TestFilter.all,
    label: 'جميع الأصناف',
    count: 12,
    icon: FontAwesomeIcons.layerGroup,
  ),
  AppFilterItem(
    value: _TestFilter.matched,
    label: 'الأصناف المطابقة',
    count: 5,
    icon: FontAwesomeIcons.check,
  ),
  AppFilterItem(
    value: _TestFilter.shortage,
    label: 'أصناف العجز في المخزون',
    accentColor: Colors.red,
  ),
];

const _sortOptions = <AppSortOption<_TestSort>>[
  AppSortOption(
    value: _TestSort.name,
    label: 'Sort by Name Ascending',
    shortLabel: 'Name',
    icon: FontAwesomeIcons.arrowDownAZ,
  ),
  AppSortOption(
    value: _TestSort.discrepancies,
    label: 'Sort by Discrepancies Descending',
    shortLabel: 'Discrepancies',
    icon: FontAwesomeIcons.triangleExclamation,
  ),
];

const _arabicSortOptions = <AppSortOption<_TestSort>>[
  AppSortOption(
    value: _TestSort.name,
    label: 'الترتيب حسب الاسم تصاعديا',
    shortLabel: 'الاسم',
    icon: FontAwesomeIcons.arrowDownAZ,
  ),
  AppSortOption(
    value: _TestSort.discrepancies,
    label: 'الترتيب حسب الفروقات تنازليا',
    shortLabel: 'الفروقات',
    icon: FontAwesomeIcons.triangleExclamation,
  ),
];

Future<void> _pumpHarness(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(400, 800),
  TextDirection direction = TextDirection.ltr,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark
          ? AppTheme.dark()
          : AppTheme.light(),
      home: Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: Align(
              alignment: AlignmentDirectional.topStart,
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('AppSearchField', () {
    testWidgets(
      'typing a -> ab -> abc does not rebuild inner TextFormField and keeps focus',
      (tester) async {
        final controller = TextEditingController();
        final focusNode = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focusNode.dispose);

        await _pumpHarness(
          tester,
          child: AppSearchField(
            controller: controller,
            focusNode: focusNode,
            hint: 'Search items',
          ),
        );

        await tester.tap(find.byType(TextFormField));
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);

        await tester.enterText(find.byType(TextFormField), 'a');
        await tester.pump();

        final formFieldAfterA = tester.widget<TextFormField>(
          find.byType(TextFormField),
        );
        final editableStateAfterA = tester.state<EditableTextState>(
          find.byType(EditableText),
        );

        for (final next in ['ab', 'abc']) {
          await tester.enterText(find.byType(TextFormField), next);
          await tester.pump();

          expect(
            identical(
              tester.widget<TextFormField>(find.byType(TextFormField)),
              formFieldAfterA,
            ),
            isTrue,
            reason: 'TextFormField should not rebuild when typing "$next"',
          );
          expect(
            identical(
              tester.state<EditableTextState>(find.byType(EditableText)),
              editableStateAfterA,
            ),
            isTrue,
          );
          expect(focusNode.hasFocus, isTrue);
        }
      },
    );

    testWidgets(
      'clear button has >= 48x48dp touch target, clears text, and fires callbacks',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        final changedValues = <String>[];
        var clearedCount = 0;

        await _pumpHarness(
          tester,
          child: AppSearchField(
            controller: controller,
            clearTooltip: 'Clear query',
            onChanged: changedValues.add,
            onClear: () => clearedCount++,
          ),
        );

        expect(find.byType(IconButton), findsNothing);

        await tester.enterText(find.byType(TextFormField), 'sku-100');
        await tester.pump();

        final clearFinder = find.byType(IconButton);
        expect(clearFinder, findsOneWidget);
        final clearSize = tester.getSize(clearFinder);
        expect(clearSize.width, greaterThanOrEqualTo(48));
        expect(clearSize.height, greaterThanOrEqualTo(48));

        await tester.tap(find.byTooltip('Clear query'));
        await tester.pump();

        expect(controller.text, isEmpty);
        expect(changedValues.last, '');
        expect(clearedCount, 1);
        expect(find.byType(IconButton), findsNothing);
      },
    );

    testWidgets(
      'debounceDuration batches rapid edits and cancels pending timer on clear',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        final changedValues = <String>[];
        var clearCalls = 0;

        await _pumpHarness(
          tester,
          child: AppSearchField(
            controller: controller,
            clearTooltip: 'Clear',
            debounceDuration: const Duration(milliseconds: 250),
            onChanged: changedValues.add,
            onClear: () => clearCalls++,
          ),
        );

        await tester.enterText(find.byType(TextFormField), 'a');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextFormField), 'ab');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextFormField), 'abc');
        await tester.pump(const Duration(milliseconds: 200));

        expect(changedValues, isEmpty);

        await tester.pump(const Duration(milliseconds: 60));
        expect(changedValues, ['abc']);

        await tester.enterText(find.byType(TextFormField), 'xyz');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byTooltip('Clear'));
        await tester.pump();

        expect(changedValues, ['abc', '']);
        expect(clearCalls, 1);

        await tester.pump(const Duration(milliseconds: 300));
        expect(changedValues, ['abc', '']);
      },
    );

    testWidgets(
      'onSubmitted flushes pending debounce immediately without duplicate fire',
      (tester) async {
        final changedValues = <String>[];
        final submittedValues = <String>[];

        await _pumpHarness(
          tester,
          child: AppSearchField(
            debounceDuration: const Duration(milliseconds: 250),
            onChanged: changedValues.add,
            onSubmitted: submittedValues.add,
          ),
        );

        await tester.enterText(find.byType(TextFormField), 'barcode-9');
        await tester.pump(const Duration(milliseconds: 100));
        expect(changedValues, isEmpty);

        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();

        expect(changedValues, ['barcode-9']);
        expect(submittedValues, ['barcode-9']);

        await tester.pump(const Duration(milliseconds: 300));
        expect(changedValues, ['barcode-9']);
      },
    );

    testWidgets(
      'IME composing defers debounce flush until composition commits',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        final changedValues = <String>[];

        await _pumpHarness(
          tester,
          child: AppSearchField(
            controller: controller,
            debounceDuration: const Duration(milliseconds: 250),
            onChanged: changedValues.add,
          ),
        );

        await tester.tap(find.byType(TextFormField));
        await tester.pump();

        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'あ',
            selection: TextSelection.collapsed(offset: 1),
            composing: TextRange(start: 0, end: 1),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(changedValues, isEmpty);

        // Committing composition clears the composing range without changing text.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'あ',
            selection: TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pump();

        // 150ms after commit (300ms after initial keystroke) must still be debounced.
        await tester.pump(const Duration(milliseconds: 150));
        expect(changedValues, isEmpty);

        await tester.pump(const Duration(milliseconds: 110));
        expect(changedValues, ['あ']);
      },
    );
  });

  group('AppFilterBar', () {
    testWidgets(
      'chips meet >= 48dp interactive height, render count badges, and fire onChanged',
      (tester) async {
        _TestFilter? lastSelected;

        await _pumpHarness(
          tester,
          child: AppFilterBar<_TestFilter>(
            items: _filterItems,
            selectedValue: _TestFilter.all,
            onChanged: (value) => lastSelected = value,
          ),
        );

        for (final finder in [
          find.byKey(const ValueKey<_TestFilter>(_TestFilter.all)),
          find.byKey(const ValueKey<_TestFilter>(_TestFilter.matched)),
          find.byKey(const ValueKey<_TestFilter>(_TestFilter.shortage)),
        ]) {
          final inkWell = find.descendant(
            of: finder,
            matching: find.byType(InkWell),
          );
          expect(
            tester.getSize(inkWell).height,
            greaterThanOrEqualTo(48),
          );
        }

        expect(find.text('12'), findsOneWidget);
        expect(find.text('0'), findsOneWidget);

        final shortageFinder = find.byKey(
          const ValueKey<_TestFilter>(_TestFilter.shortage),
        );
        await tester.ensureVisible(shortageFinder);
        await tester.pumpAndSettle();
        await tester.tap(shortageFinder);
        await tester.pump();
        expect(lastSelected, _TestFilter.shortage);
      },
    );

    testWidgets('empty items renders SizedBox.shrink', (tester) async {
      await _pumpHarness(
        tester,
        child: AppFilterBar<_TestFilter>(
          items: const [],
          selectedValue: _TestFilter.all,
          onChanged: (_) {},
        ),
      );

      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets(
      'exposes Semantics(selected: ..., button: true) with count and custom label',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await _pumpHarness(
            tester,
            child: AppFilterBar<_TestFilter>(
              items: const [
                AppFilterItem(
                  value: _TestFilter.all,
                  label: 'All',
                  count: 12,
                ),
                AppFilterItem(
                  value: _TestFilter.matched,
                  label: 'Matched',
                  count: 3,
                ),
                AppFilterItem(
                  value: _TestFilter.shortage,
                  label: 'Shortage',
                  semanticLabel: 'Custom shortage filter',
                ),
              ],
              selectedValue: _TestFilter.all,
              onChanged: (_) {},
            ),
          );

          expect(
            tester.getSemantics(
              find.byKey(const ValueKey<_TestFilter>(_TestFilter.all)),
            ),
            matchesSemantics(
              label: 'All (12)',
              isButton: true,
              isSelected: true,
              hasSelectedState: true,
            ),
          );

          expect(
            tester.getSemantics(
              find.byKey(const ValueKey<_TestFilter>(_TestFilter.matched)),
            ),
            matchesSemantics(
              label: 'Matched (3)',
              isButton: true,
              isSelected: false,
              hasSelectedState: true,
            ),
          );

          expect(
            tester.getSemantics(
              find.byKey(const ValueKey<_TestFilter>(_TestFilter.shortage)),
            ),
            matchesSemantics(
              label: 'Custom shortage filter',
              isButton: true,
              isSelected: false,
              hasSelectedState: true,
            ),
          );
        } finally {
          handle.dispose();
        }
      },
    );

    for (final direction in TextDirection.values) {
      for (final wrap in [false, true]) {
        testWidgets(
          'renders without overflow at 320dp and 1.3x scale ($direction, wrap=$wrap)',
          (tester) async {
            final items = direction == TextDirection.rtl
                ? _arabicFilterItems
                : _filterItems;

            await _pumpHarness(
              tester,
              size: const Size(320, 600),
              direction: direction,
              textScale: 1.3,
              child: AppFilterBar<_TestFilter>(
                items: items,
                selectedValue: _TestFilter.matched,
                wrap: wrap,
                onChanged: (_) {},
              ),
            );

            expect(tester.takeException(), isNull);

            if (!wrap) {
              final firstRect = tester.getRect(
                find.byKey(const ValueKey<_TestFilter>(_TestFilter.all)),
              );
              final secondRect = tester.getRect(
                find.byKey(const ValueKey<_TestFilter>(_TestFilter.matched)),
              );
              if (direction == TextDirection.ltr) {
                expect(firstRect.left, lessThan(secondRect.left));
              } else {
                expect(firstRect.right, greaterThan(secondRect.right));
              }
            }
          },
        );
      }
    }
  });

  group('AppSortButton', () {
    testWidgets(
      'meets >= 48x48dp touch target in icon-only and showLabel modes and selects option',
      (tester) async {
        var selected = _TestSort.name;

        await _pumpHarness(
          tester,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppSortButton<_TestSort>(
                key: const ValueKey('iconSort'),
                options: _sortOptions,
                selectedValue: selected,
                defaultValue: _TestSort.name,
                tooltip: 'Sort options',
                onChanged: (value) => selected = value,
              ),
              const SizedBox(height: 12),
              AppSortButton<_TestSort>(
                key: const ValueKey('labeledSort'),
                options: _sortOptions,
                selectedValue: selected,
                defaultValue: _TestSort.name,
                showLabel: true,
                onChanged: (value) => selected = value,
              ),
            ],
          ),
        );

        final iconSize = tester.getSize(find.byKey(const ValueKey('iconSort')));
        expect(iconSize.width, greaterThanOrEqualTo(48));
        expect(iconSize.height, greaterThanOrEqualTo(48));

        final labeledSize = tester.getSize(
          find.byKey(const ValueKey('labeledSort')),
        );
        expect(labeledSize.width, greaterThanOrEqualTo(48));
        expect(labeledSize.height, greaterThanOrEqualTo(48));

        await tester.tap(find.byKey(const ValueKey('iconSort')));
        await tester.pumpAndSettle();

        expect(find.text('Sort by Name Ascending'), findsOneWidget);
        expect(find.text('Sort by Discrepancies Descending'), findsOneWidget);

        await tester.tap(find.text('Sort by Discrepancies Descending'));
        await tester.pumpAndSettle();

        expect(selected, _TestSort.discrepancies);
      },
    );

    testWidgets(
      'icon-only mode displays active indicator dot only when selectedValue != defaultValue',
      (tester) async {
        final dotFinder = find.byWidgetPredicate(
          (w) => w is SizedBox && w.width == 6 && w.height == 6,
        );

        // Selected == default -> no dot
        await _pumpHarness(
          tester,
          child: AppSortButton<_TestSort>(
            options: _sortOptions,
            selectedValue: _TestSort.name,
            defaultValue: _TestSort.name,
            onChanged: (_) {},
          ),
        );
        expect(dotFinder, findsNothing);

        // Selected != default -> dot visible
        await _pumpHarness(
          tester,
          child: AppSortButton<_TestSort>(
            options: _sortOptions,
            selectedValue: _TestSort.discrepancies,
            defaultValue: _TestSort.name,
            onChanged: (_) {},
          ),
        );
        expect(dotFinder, findsOneWidget);

        // defaultValue == null -> no dot
        await _pumpHarness(
          tester,
          child: AppSortButton<_TestSort>(
            options: _sortOptions,
            selectedValue: _TestSort.discrepancies,
            onChanged: (_) {},
          ),
        );
        expect(dotFinder, findsNothing);
      },
    );

    testWidgets('empty options renders SizedBox.shrink', (tester) async {
      await _pumpHarness(
        tester,
        child: AppSortButton<_TestSort>(
          options: const [],
          selectedValue: _TestSort.name,
          onChanged: (_) {},
        ),
      );

      expect(find.byType(PopupMenuButton<_TestSort>), findsNothing);
    });

    for (final direction in TextDirection.values) {
      testWidgets(
        'showLabel constrains long labels without overflow at 1.3x scale ($direction)',
        (tester) async {
          final longLabel = direction == TextDirection.rtl
              ? 'عنوان ترتيب طويل جدا يجب أن يلتف أو يختصر بدون تجاوز الحدود'
              : 'Extremely Long Sort Option Label That Must Ellipsize Cleanly';

          await _pumpHarness(
            tester,
            size: const Size(240, 400),
            direction: direction,
            textScale: 1.3,
            child: AppSortButton<_TestSort>(
              options: [
                AppSortOption(
                  value: _TestSort.name,
                  label: longLabel,
                  icon: FontAwesomeIcons.arrowDownAZ,
                ),
              ],
              selectedValue: _TestSort.name,
              defaultValue: _TestSort.discrepancies,
              showLabel: true,
              onChanged: (_) {},
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.text(longLabel), findsOneWidget);
        },
      );
    }
  });

  group('AppSearchFilterBar', () {
    for (final width in [320.0, 900.0]) {
      for (final direction in TextDirection.values) {
        testWidgets(
          'responsive layout at ${width.toInt()}dp and 1.3x scale ($direction)',
          (tester) async {
            final controller = TextEditingController(text: 'sku');
            addTearDown(controller.dispose);
            final isRtl = direction == TextDirection.rtl;
            final isWide = width >= AppBreakpoints.medium;

            await _pumpHarness(
              tester,
              size: Size(width, 600),
              direction: direction,
              textScale: 1.3,
              child: AppSearchFilterBar<_TestFilter, _TestSort>(
                searchController: controller,
                searchHint: isRtl ? 'ابحث' : 'Search',
                onSearchChanged: (_) {},
                onSearchClear: () {},
                filters: isRtl ? _arabicFilterItems : _filterItems,
                selectedFilter: _TestFilter.shortage,
                defaultFilter: _TestFilter.all,
                onFilterChanged: (_) {},
                sortOptions: isRtl ? _arabicSortOptions : _sortOptions,
                selectedSort: _TestSort.discrepancies,
                defaultSort: _TestSort.name,
                onSortChanged: (_) {},
                trailingAction: IconButton(
                  onPressed: () {},
                  icon: const FaIcon(FontAwesomeIcons.barcode),
                ),
                resultsCountText: isRtl ? '5 نتائج' : '5 results',
                resetLabel: isRtl ? 'إعادة ضبط' : 'Reset',
              ),
            );

            expect(tester.takeException(), isNull);

            final sortButton = tester.widget<AppSortButton<_TestSort>>(
              find.byType(AppSortButton<_TestSort>),
            );
            expect(sortButton.showLabel, isWide);

            // Narrow width shows sort pill inside summary strip; wide omits it
            // because AppSortButton already displays the label inline.
            final sortShortLabel = isRtl ? 'الفروقات' : 'Discrepancies';
            expect(
              find.descendant(
                of: find.byType(AppSortButton<_TestSort>),
                matching: find.text(sortShortLabel),
              ),
              isWide ? findsOneWidget : findsNothing,
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('activeCriteriaSummary')),
                matching: find.text(sortShortLabel),
              ),
              isWide ? findsNothing : findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('activeCriteriaSummary')),
              findsOneWidget,
            );

            final searchCenter = tester.getCenter(find.byType(AppSearchField));
            final sortCenter = tester.getCenter(
              find.byType(AppSortButton<_TestSort>),
            );
            if (isRtl) {
              expect(sortCenter.dx, lessThan(searchCenter.dx));
            } else {
              expect(sortCenter.dx, greaterThan(searchCenter.dx));
            }
          },
        );
      }
    }

    testWidgets(
      'active summary strip appears only when query, filter, or sort is non-default',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        var selectedFilter = _TestFilter.all;
        var selectedSort = _TestSort.name;
        var showActiveSummary = true;
        late StateSetter rebuildHost;

        await _pumpHarness(
          tester,
          size: const Size(400, 600),
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuildHost = setState;
              return AppSearchFilterBar<_TestFilter, _TestSort>(
                searchController: controller,
                searchHint: 'Search',
                onSearchChanged: (_) {},
                onSearchClear: () {},
                filters: _filterItems,
                selectedFilter: selectedFilter,
                defaultFilter: _TestFilter.all,
                onFilterChanged: (v) => setState(() => selectedFilter = v),
                sortOptions: _sortOptions,
                selectedSort: selectedSort,
                defaultSort: _TestSort.name,
                onSortChanged: (v) => setState(() => selectedSort = v),
                resultsCountText: '3 items',
                resetLabel: 'Reset',
                showActiveSummary: showActiveSummary,
              );
            },
          ),
        );

        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );

        // Whitespace-only query does not reveal the strip.
        await tester.enterText(find.byType(TextFormField), '   ');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );

        // Non-empty query reveals strip.
        await tester.enterText(find.byType(TextFormField), 'milk');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );
        expect(find.text('3 items'), findsOneWidget);

        // Clear query -> hidden again.
        controller.clear();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );

        // Non-default filter reveals strip.
        rebuildHost(() => selectedFilter = _TestFilter.shortage);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );

        // showActiveSummary: false suppresses strip.
        rebuildHost(() => showActiveSummary = false);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );
      },
    );

    testWidgets(
      '1-tap Reset resets query, filter, and sort (and delegates to onResetAll when set)',
      (tester) async {
        final controller = TextEditingController(text: 'coffee');
        addTearDown(controller.dispose);
        var selectedFilter = _TestFilter.shortage;
        var selectedSort = _TestSort.discrepancies;
        var searchClearCount = 0;

        await _pumpHarness(
          tester,
          size: const Size(390, 600),
          child: StatefulBuilder(
            builder: (context, setState) =>
                AppSearchFilterBar<_TestFilter, _TestSort>(
                  searchController: controller,
                  searchHint: 'Search',
                  onSearchChanged: (_) {},
                  onSearchClear: () => searchClearCount++,
                  filters: _filterItems,
                  selectedFilter: selectedFilter,
                  defaultFilter: _TestFilter.all,
                  onFilterChanged: (v) => setState(() => selectedFilter = v),
                  sortOptions: _sortOptions,
                  selectedSort: selectedSort,
                  defaultSort: _TestSort.name,
                  onSortChanged: (v) => setState(() => selectedSort = v),
                  resetLabel: 'Reset',
                ),
          ),
        );

        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );

        await tester.tap(find.text('Reset'));
        await tester.pumpAndSettle();

        expect(controller.text, isEmpty);
        expect(searchClearCount, 1);
        expect(selectedFilter, _TestFilter.all);
        expect(selectedSort, _TestSort.name);
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );

        // Custom onResetAll callback delegation.
        var customResetCalls = 0;
        await _pumpHarness(
          tester,
          size: const Size(390, 600),
          child: AppSearchFilterBar<_TestFilter, _TestSort>(
            searchController: controller,
            searchHint: 'Search',
            onSearchChanged: (_) {},
            onSearchClear: () {},
            filters: _filterItems,
            selectedFilter: _TestFilter.matched,
            defaultFilter: _TestFilter.all,
            onFilterChanged: (_) {},
            onResetAll: () => customResetCalls++,
          ),
        );

        await tester.tap(find.byType(IconButton).last);
        await tester.pump();
        expect(customResetCalls, 1);
      },
    );

    testWidgets(
      'rebuild isolation keeps inner TextFormField and focus across keystrokes and filter taps',
      (tester) async {
        final controller = TextEditingController();
        final focusNode = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focusNode.dispose);
        var selectedFilter = _TestFilter.all;

        await _pumpHarness(
          tester,
          size: const Size(420, 600),
          child: StatefulBuilder(
            builder: (context, setState) =>
                AppSearchFilterBar<_TestFilter, _TestSort>(
                  searchController: controller,
                  searchFocusNode: focusNode,
                  searchHint: 'Search',
                  onSearchChanged: (_) {},
                  onSearchClear: () {},
                  filters: _filterItems,
                  selectedFilter: selectedFilter,
                  defaultFilter: _TestFilter.all,
                  onFilterChanged: (v) => setState(() => selectedFilter = v),
                  sortOptions: _sortOptions,
                  selectedSort: _TestSort.name,
                  defaultSort: _TestSort.name,
                  onSortChanged: (_) {},
                  resetLabel: 'Reset',
                ),
          ),
        );

        expect(
          find.descendant(
            of: find.byType(AppSearchFilterBar<_TestFilter, _TestSort>),
            matching: find.byType(RepaintBoundary),
          ),
          findsWidgets,
        );

        await tester.tap(find.byType(TextFormField));
        await tester.pump();

        await tester.enterText(find.byType(TextFormField), 'a');
        await tester.pumpAndSettle();

        final formFieldAfterA = tester.widget<TextFormField>(
          find.byType(TextFormField),
        );
        final editableStateAfterA = tester.state<EditableTextState>(
          find.byType(EditableText),
        );

        for (final next in ['ab', 'abc']) {
          await tester.enterText(find.byType(TextFormField), next);
          await tester.pump();

          expect(
            identical(
              tester.widget<TextFormField>(find.byType(TextFormField)),
              formFieldAfterA,
            ),
            isTrue,
          );
          expect(
            identical(
              tester.state<EditableTextState>(find.byType(EditableText)),
              editableStateAfterA,
            ),
            isTrue,
          );
          expect(focusNode.hasFocus, isTrue);
        }

        // Updating filter state in parent preserves EditableTextState and query.
        await tester.tap(
          find.byKey(const ValueKey<_TestFilter>(_TestFilter.matched)),
        );
        await tester.pumpAndSettle();

        expect(selectedFilter, _TestFilter.matched);
        expect(controller.text, 'abc');
        expect(
          identical(
            tester.state<EditableTextState>(find.byType(EditableText)),
            editableStateAfterA,
          ),
          isTrue,
        );
      },
    );
  });
}
