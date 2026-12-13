import 'package:app_ui/app_ui.dart';
import 'package:feature_stock_count/feature_stock_count.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_event.dart';
import 'package:feature_stock_count/src/presentation/widgets/quick_count_bottom_sheet.dart';
import 'package:feature_stock_count/src/presentation/widgets/stock_search_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

void main() {
  Widget wrap({
    required Widget child,
    Locale locale = const Locale('en'),
    ThemeData? theme,
  }) {
    return MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: theme ?? AppTheme.light(),
      home: Scaffold(body: child),
    );
  }

  testWidgets('QuickCountBottomSheet custom keypad and +1 chip work in RTL Arabic dark mode', (
    tester,
  ) async {
    final item = StockCountItem(
      id: 'i1',
      sessionId: 's1',
      sku: 'SKU-1',
      barcode: '111',
      name: 'Mineral Water',
      subUnitFactor: 24,
      analyticalUnitFactor: 1,
      expectedBreakdown: const StockQuantityBreakdown(main: 5),
      countedBreakdown: const StockQuantityBreakdown(main: 1),
      isCounted: true,
      updatedAt: DateTime(2026),
    );

    QuickCountResult? poppedResult;

    await tester.pumpWidget(
      wrap(
        locale: const Locale('ar'),
        theme: AppTheme.dark(),
        child: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                poppedResult = await QuickCountBottomSheet.show(
                  context,
                  item: item,
                  activeUnit: StockCountUnitLevel.main,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Tap digit '4' then '+1' => 5
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('+1'));
    await tester.pump();

    // Save button in Arabic ("حفظ")
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(poppedResult, isNotNull);
    expect(poppedResult!.main, 5);
  });

  testWidgets('StockSearchFilterBar renders filter pills and sort menu in RTL', (
    tester,
  ) async {
    final ctrl = TextEditingController();
    var selectedFilter = StockCountFilter.all;
    var selectedSort = StockItemsSort.nameAsc;

    await tester.pumpWidget(
      wrap(
        locale: const Locale('ar'),
        child: StockSearchFilterBar<StockCountFilter, StockItemsSort>(
          searchController: ctrl,
          searchHint: 'بحث...',
          onSearchChanged: (_) {},
          onSearchClear: ctrl.clear,
          filters: const [
            StockFilterChipItem(
              value: StockCountFilter.all,
              label: 'الكل',
              count: 10,
            ),
            StockFilterChipItem(
              value: StockCountFilter.uncounted,
              label: 'غير مجرود',
              count: 4,
            ),
          ],
          selectedFilter: selectedFilter,
          onFilterChanged: (f) => selectedFilter = f,
          sortOptions: const [
            StockSortOption(
              value: StockItemsSort.nameAsc,
              label: 'الاسم',
              icon: FontAwesomeIcons.arrowDownAZ,
            ),
            StockSortOption(
              value: StockItemsSort.varianceDesc,
              label: 'أكبر فارق',
              icon: FontAwesomeIcons.triangleExclamation,
            ),
          ],
          selectedSort: selectedSort,
          defaultSort: StockItemsSort.nameAsc,
          onSortChanged: (s) => selectedSort = s,
        ),
      ),
    );

    await tester.tap(find.text('غير مجرود'));
    await tester.pump();
    expect(selectedFilter, StockCountFilter.uncounted);

    await tester.tap(find.byType(PopupMenuButton<StockItemsSort>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أكبر فارق'));
    await tester.pumpAndSettle();
    expect(selectedSort, StockItemsSort.varianceDesc);

    ctrl.dispose();
  });
}
