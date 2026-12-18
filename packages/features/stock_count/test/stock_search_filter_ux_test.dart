import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:feature_stock_count/feature_stock_count.dart';
import 'package:feature_stock_count/src/domain/repositories/stock_count_repository.dart';
import 'package:feature_stock_count/src/domain/usecases/apply_batch_counts.dart';
import 'package:feature_stock_count/src/domain/usecases/compare_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/create_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/delete_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/finalize_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/get_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/link_barcode_to_item.dart';
import 'package:feature_stock_count/src/domain/usecases/list_session_items.dart';
import 'package:feature_stock_count/src/domain/usecases/list_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/merge_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/record_item_count.dart';
import 'package:feature_stock_count/src/domain/usecases/upsert_stock_item.dart';
import 'package:feature_stock_count/src/locator.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_comparison/stock_comparison_cubit.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_event.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_event.dart';
import 'package:feature_stock_count/src/presentation/screens/quick_stock_count_screen.dart';
import 'package:feature_stock_count/src/presentation/screens/stock_comparison_screen.dart';
import 'package:feature_stock_count/src/presentation/widgets/quick_count_bottom_sheet.dart';
import 'package:feature_stock_count/src/presentation/widgets/quick_count_grid_tile.dart';
import 'package:feature_stock_count/src/presentation/widgets/quick_count_spotlight_card.dart';
import 'package:feature_stock_count/src/presentation/widgets/stock_count_item_tile.dart';
import 'package:feature_stock_count/src/presentation/widgets/stock_search_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rev_sync/rev_sync.dart';

class _MockRepo extends Mock implements StockCountRepository {}

class _MockSyncController extends Mock implements StockCountSyncController {}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(390, 800),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.light(),
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: widget!,
      ),
      home: child,
    ),
  );
}

StockSessionsBloc _createSessionsBloc(
  StockCountRepository repo,
  StockCountSyncController sync,
) {
  return StockSessionsBloc(
    ListStockSessionsUseCase(repo),
    CreateStockSessionUseCase(repo),
    DeleteStockSessionUseCase(repo),
    MergeStockSessionsUseCase(repo),
    sync,
  );
}

StockCountDetailBloc _createDetailBloc(StockCountRepository repo) {
  return StockCountDetailBloc(
    GetStockSessionUseCase(repo),
    ListSessionItemsPageUseCase(repo),
    ListSessionItemsUseCase(repo),
    RecordItemCountUseCase(repo),
    SetItemCountedQtyUseCase(repo),
    ApplyBatchCountsUseCase(repo),
    UpsertStockItemUseCase(repo),
    LinkBarcodeToItemUseCase(repo),
    FinalizeStockSessionUseCase(repo),
  );
}

StockComparisonCubit _createComparisonCubit(StockCountRepository repo) {
  return StockComparisonCubit(
    CompareStockSessionsUseCase(repo),
    SetItemCountedQtyUseCase(repo),
  );
}

void main() {
  final now = DateTime.utc(2026, 4, 1);

  final activeSession = StockCountSession(
    id: 's1',
    title: 'Warehouse Main Audit',
    warehouseName: 'Riyadh WH-1',
    status: StockCountStatus.inProgress,
    createdAt: now,
    updatedAt: now,
    totalItems: 3,
    countedItems: 2,
    matchedItems: 1,
    discrepancyItems: 1,
  );

  final completedSession = StockCountSession(
    id: 's2',
    title: 'Completed Cycle',
    warehouseName: 'Jeddah WH-2',
    status: StockCountStatus.completed,
    createdAt: now.subtract(const Duration(days: 1)),
    updatedAt: now.subtract(const Duration(hours: 2)),
    completedAt: now,
    totalItems: 2,
    countedItems: 2,
    matchedItems: 2,
    discrepancyItems: 0,
  );

  final uncountedItem = StockCountItem(
    id: 'i1',
    sessionId: 's1',
    sku: 'SKU-101',
    barcode: '111111',
    name: 'Mineral Water 500ml',
    subUnitFactor: 24,
    analyticalUnitFactor: 1,
    expectedBreakdown: const StockQuantityBreakdown(main: 5),
    expectedQty: 5,
    isCounted: false,
    updatedAt: now,
  );

  final varianceItem = StockCountItem(
    id: 'i2',
    sessionId: 's1',
    sku: 'SKU-202',
    barcode: '222222',
    name: 'Whole Milk 1L',
    subUnitFactor: 12,
    analyticalUnitFactor: 1,
    expectedBreakdown: const StockQuantityBreakdown(main: 10),
    countedBreakdown: const StockQuantityBreakdown(main: 7),
    expectedQty: 10,
    countedQty: 7,
    isCounted: true,
    updatedAt: now,
  );

  final matchedItem = StockCountItem(
    id: 'i3',
    sessionId: 's1',
    sku: 'SKU-303',
    barcode: '333333',
    name: 'Arabica Coffee 250g',
    subUnitFactor: 6,
    analyticalUnitFactor: 1,
    expectedBreakdown: const StockQuantityBreakdown(main: 4),
    countedBreakdown: const StockQuantityBreakdown(main: 4),
    expectedQty: 4,
    countedQty: 4,
    isCounted: true,
    updatedAt: now,
  );

  setUpAll(() {
    registerFallbackValue(StockItemsFilter.all);
    registerFallbackValue(StockItemsSort.nameAsc);
    registerFallbackValue(
      const CreateStockSessionInput(title: 't', warehouseName: 'w'),
    );
    registerFallbackValue(
      const StockCountItemInput(
        sessionId: 's1',
        sku: 'SKU',
        barcode: '111',
        name: 'Item',
      ),
    );
  });

  late _MockRepo repo;
  late _MockSyncController sync;
  late StreamController<SyncStatus> syncStreamCtrl;

  setUp(() async {
    await getIt.reset();
    repo = _MockRepo();
    sync = _MockSyncController();
    syncStreamCtrl = StreamController<SyncStatus>.broadcast();

    when(() => sync.statusStream).thenAnswer((_) => syncStreamCtrl.stream);
    when(() => sync.statusNow).thenReturn(SyncStatus.idle);
    when(() => sync.sync()).thenAnswer((_) async {});

    when(() => repo.listSessions()).thenAnswer(
      (_) async => [activeSession, completedSession],
    );
    when(() => repo.getSession('s1')).thenAnswer((_) async => activeSession);
    when(() => repo.getSession('s2')).thenAnswer((_) async => completedSession);
    when(() => repo.listItems('s1')).thenAnswer(
      (_) async => [uncountedItem, varianceItem, matchedItem],
    );
    when(() => repo.listItems('s2')).thenAnswer(
      (_) async => [
        matchedItem.copyWith(id: 's2-i1', sessionId: 's2'),
        varianceItem.copyWith(
          id: 's2-i2',
          sessionId: 's2',
          countedBreakdown: const StockQuantityBreakdown(main: 4),
          countedQty: 4,
        ),
      ],
    );
    when(
      () => repo.listItemsPage(
        sessionId: any(named: 'sessionId'),
        query: any(named: 'query'),
        filter: any(named: 'filter'),
        positiveExpectedOnly: any(named: 'positiveExpectedOnly'),
        includeTotalCount: any(named: 'includeTotalCount'),
        sort: any(named: 'sort'),
        offset: any(named: 'offset'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((inv) async {
      final query = (inv.namedArguments[#query] as String? ?? '')
          .trim()
          .toLowerCase();
      final filter =
          inv.namedArguments[#filter] as StockItemsFilter? ??
          StockItemsFilter.all;
      final all = [uncountedItem, varianceItem, matchedItem];
      final filtered = all.where((item) {
        final matchesFilter = switch (filter) {
          StockItemsFilter.all => true,
          StockItemsFilter.counted => item.isCounted,
          StockItemsFilter.uncounted => !item.isCounted,
          StockItemsFilter.zeroExpected => item.expectedTotalUnits == 0,
          StockItemsFilter.negativeExpected => item.expectedTotalUnits < 0,
          StockItemsFilter.matched =>
            item.varianceKind == StockVarianceKind.matched,
          StockItemsFilter.surplus =>
            item.varianceKind == StockVarianceKind.surplus,
          StockItemsFilter.shortage =>
            item.varianceKind == StockVarianceKind.shortage,
          StockItemsFilter.variance =>
            item.varianceKind == StockVarianceKind.surplus ||
                item.varianceKind == StockVarianceKind.shortage,
        };
        if (!matchesFilter) return false;
        if (query.isEmpty) return true;
        return item.name.toLowerCase().contains(query) ||
            item.sku.toLowerCase().contains(query) ||
            item.barcode.toLowerCase().contains(query);
      }).toList();
      return StockItemsPage(
        items: filtered,
        totalMatching: filtered.length,
        hasMore: false,
      );
    });

    getIt
      ..registerFactory<StockSessionsBloc>(
        () => _createSessionsBloc(repo, sync),
      )
      ..registerFactory<StockCountDetailBloc>(() => _createDetailBloc(repo))
      ..registerFactory<StockComparisonCubit>(
        () => _createComparisonCubit(repo),
      );
  });

  tearDown(() async {
    await syncStreamCtrl.close();
    await getIt.reset();
  });

  group('1. StockSearchFilterBar across all 4 screens', () {
    testWidgets(
      'StockSessionsListScreen: delegates to AppSearchFilterBar, shows active summary & 1-tap reset, and distinguishes empty-search vs true-empty',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        await _pumpScreen(tester, child: const StockSessionsListScreen());
        await tester.pumpAndSettle();

        expect(
          find.byType(
            StockSearchFilterBar<StockSessionsFilter, StockSessionsSort>,
          ),
          findsOneWidget,
        );
        expect(
          find.byType(
            AppSearchFilterBar<StockSessionsFilter, StockSessionsSort>,
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );

        // Select non-default filter -> summary strip + results count + Reset appear.
        await tester.tap(
          find.byKey(
            const ValueKey<StockSessionsFilter>(StockSessionsFilter.completed),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );
        expect(find.text(l10n.stockCountResultsCount(1)), findsOneWidget);
        expect(find.text('Completed Cycle'), findsOneWidget);
        expect(find.text('Warehouse Main Audit'), findsNothing);

        // Type non-matching query -> shows stockCountNoMatchingResults + Reset filters.
        await tester.enterText(find.byType(TextFormField), 'zzzz-none');
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();

        expect(find.text(l10n.stockCountNoMatchingResults), findsOneWidget);
        expect(find.text(l10n.stockCountEmptySessions), findsNothing);

        // Tap Reset filters in empty-search view -> restores all sessions and clears text.
        await tester.tap(find.text(l10n.stockCountResetFilters).last);
        await tester.pumpAndSettle();

        expect(find.text('Warehouse Main Audit'), findsOneWidget);
        expect(find.text('Completed Cycle'), findsOneWidget);
        expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField))
              .controller
              ?.text,
          isEmpty,
        );
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );

        // True empty state when repo has 0 sessions.
        when(() => repo.listSessions()).thenAnswer((_) async => const []);
        await _pumpScreen(
          tester,
          child: const StockSessionsListScreen(key: ValueKey('empty-sessions')),
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.stockCountEmptySessions), findsOneWidget);
      },
    );

    testWidgets(
      'StockCountSessionScreen: delegates to AppSearchFilterBar, shows active summary + 1-tap reset, and empty-search state',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        await _pumpScreen(
          tester,
          child: const StockCountSessionScreen(sessionId: 's1'),
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(StockSearchFilterBar<StockCountFilter, StockItemsSort>),
          findsOneWidget,
        );
        expect(
          find.byType(AppSearchFilterBar<StockCountFilter, StockItemsSort>),
          findsOneWidget,
        );

        // Select shortage filter.
        final shortageChip = find.byKey(
          const ValueKey<StockCountFilter>(StockCountFilter.shortage),
        );
        await tester.ensureVisible(shortageChip);
        await tester.pumpAndSettle();
        await tester.tap(shortageChip);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );
        expect(find.text(l10n.stockCountResultsCount(1)), findsOneWidget);
        expect(find.text('Whole Milk 1L'), findsOneWidget);

        // Search non-matching -> empty-search view.
        await tester.enterText(find.byType(TextFormField), 'no-match-xyz');
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();

        expect(find.text(l10n.stockCountNoMatchingResults), findsOneWidget);

        // Tap Reset in active summary strip.
        await tester.tap(find.text(l10n.stockCountResetFilters).first);
        await tester.pumpAndSettle();

        expect(find.text('Mineral Water 500ml'), findsOneWidget);
        expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField))
              .controller
              ?.text,
          isEmpty,
        );
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'QuickStockCountScreen: delegates to AppSearchFilterBar, supports sort & 1-tap reset, and shows no-matching state',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final detailBloc = _createDetailBloc(repo)
          ..add(const StockCountDetailLoadRequested('s1'));
        addTearDown(detailBloc.close);

        await _pumpScreen(
          tester,
          child: BlocProvider.value(
            value: detailBloc,
            child: const QuickStockCountScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(StockSearchFilterBar<StockCountFilter, StockItemsSort>),
          findsOneWidget,
        );
        expect(
          find.byType(AppSearchFilterBar<StockCountFilter, StockItemsSort>),
          findsOneWidget,
        );

        // Change sort via AppSortButton -> active criteria strip appears.
        await tester.tap(find.byType(PopupMenuButton<StockItemsSort>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.stockCountSortVarianceDesc));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );

        // Enter non-matching query -> shows no-matching results + Reset button.
        await tester.enterText(find.byType(TextFormField), 'unknown-sku');
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();
        expect(find.text(l10n.stockCountNoMatchingResults), findsOneWidget);

        await tester.tap(find.text(l10n.stockCountResetFilters).last);
        await tester.pumpAndSettle();
        expect(find.text('Mineral Water 500ml'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'StockComparisonScreen: delegates to AppSearchFilterBar, shows active summary + 1-tap reset, and no-matching state',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        await _pumpScreen(
          tester,
          child: const StockComparisonScreen(
            sessionIdA: 's1',
            sessionIdB: 's2',
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(
            StockSearchFilterBar<StockComparisonFilter, StockComparisonSort>,
          ),
          findsOneWidget,
        );
        expect(
          find.byType(
            AppSearchFilterBar<StockComparisonFilter, StockComparisonSort>,
          ),
          findsOneWidget,
        );

        final conflictsChip = find.byKey(
          const ValueKey<StockComparisonFilter>(
            StockComparisonFilter.conflicts,
          ),
        );
        await tester.ensureVisible(conflictsChip);
        await tester.pumpAndSettle();
        await tester.tap(conflictsChip);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsOneWidget,
        );
        expect(find.text('Whole Milk 1L'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField), 'missing-sku');
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();
        expect(find.text(l10n.stockCountNoMatchingResults), findsOneWidget);

        await tester.tap(find.text(l10n.stockCountResetFilters).last);
        await tester.pumpAndSettle();
        expect(find.text('Arabica Coffee 250g'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activeCriteriaSummary')),
          findsNothing,
        );
      },
    );
  });

  group('2. UX rubric: responsive 0-overflow & >= 44-48dp touch targets', () {
    for (final locale in [const Locale('en'), const Locale('ar')]) {
      for (final size in [const Size(320, 640), const Size(900, 800)]) {
        testWidgets(
          '4 screens render with zero overflow at ${size.width.toInt()}x${size.height.toInt()}, 1.3x text scale, locale=${locale.languageCode}',
          (tester) async {
            final errors = <FlutterErrorDetails>[];
            final prevOnError = FlutterError.onError;
            FlutterError.onError = errors.add;
            addTearDown(() => FlutterError.onError = prevOnError);

            // 1) StockSessionsListScreen
            await _pumpScreen(
              tester,
              size: size,
              locale: locale,
              textScale: 1.3,
              child: const StockSessionsListScreen(),
            );
            await tester.pumpAndSettle();
            expect(errors, isEmpty, reason: 'StockSessionsListScreen overflow');

            // 2) StockCountSessionScreen
            await _pumpScreen(
              tester,
              size: size,
              locale: locale,
              textScale: 1.3,
              child: const StockCountSessionScreen(sessionId: 's1'),
            );
            await tester.pumpAndSettle();
            expect(errors, isEmpty, reason: 'StockCountSessionScreen overflow');

            // 3) QuickStockCountScreen (with spotlight item active)
            final detailBloc = _createDetailBloc(repo)
              ..add(const StockCountDetailLoadRequested('s1'));
            addTearDown(detailBloc.close);
            await _pumpScreen(
              tester,
              size: size,
              locale: locale,
              textScale: 1.3,
              child: BlocProvider.value(
                value: detailBloc,
                child: const QuickStockCountScreen(),
              ),
            );
            await tester.pumpAndSettle();
            when(
              () => repo.recordCountByBarcode(
                sessionId: 's1',
                barcode: '222222',
                delta: 1,
                unit: StockCountUnitLevel.main,
              ),
            ).thenAnswer((_) async => varianceItem);
            detailBloc.add(const StockCountBarcodeScanned('222222'));
            await tester.pumpAndSettle();
            expect(errors, isEmpty, reason: 'QuickStockCountScreen overflow');

            // 4) StockComparisonScreen
            await _pumpScreen(
              tester,
              size: size,
              locale: locale,
              textScale: 1.3,
              child: const StockComparisonScreen(
                sessionIdA: 's1',
                sessionIdB: 's2',
              ),
            );
            await tester.pumpAndSettle();
            expect(errors, isEmpty, reason: 'StockComparisonScreen overflow');
          },
        );
      }
    }

    testWidgets(
      'touch targets >= 44-48dp on filter chips, sort button, item tile buttons, grid edit, spotlight card, and numeric keypad',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        // A) StockCountSessionScreen -> AppFilterBar chips, AppSortButton, StockCountItemTile buttons
        await _pumpScreen(
          tester,
          size: const Size(420, 800),
          child: const StockCountSessionScreen(sessionId: 's1'),
        );
        await tester.pumpAndSettle();

        final chipInkWell = find.descendant(
          of: find.byKey(
            const ValueKey<StockCountFilter>(StockCountFilter.all),
          ),
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(chipInkWell).height, greaterThanOrEqualTo(48));

        final sortSize = tester.getSize(
          find.byType(AppSortButton<StockItemsSort>),
        );
        expect(sortSize.width, greaterThanOrEqualTo(48));
        expect(sortSize.height, greaterThanOrEqualTo(48));

        for (final tooltip in [
          l10n.stockCountMatchExpected,
          l10n.stockCountDecrementLabel,
          l10n.stockCountIncrementLabel,
        ]) {
          final finder = find.byTooltip(tooltip).first;
          final sz = tester.getSize(finder);
          expect(sz.width, greaterThanOrEqualTo(48), reason: '$tooltip width');
          expect(
            sz.height,
            greaterThanOrEqualTo(48),
            reason: '$tooltip height',
          );
        }

        // B) QuickCountGridTile edit button & QuickCountSpotlightCard controls
        await _pumpScreen(
          tester,
          size: const Size(390, 800),
          child: Scaffold(
            body: Column(
              children: [
                QuickCountSpotlightCard(
                  item: varianceItem,
                  activeUnit: StockCountUnitLevel.main,
                  onAdjust: (_) {},
                  onMatchExpected: () {},
                  onEdit: () {},
                ),
                SizedBox(
                  height: 180,
                  width: 190,
                  child: QuickCountGridTile(
                    item: varianceItem,
                    isHighlighted: false,
                    onTapIncrement: () {},
                    onEdit: () {},
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gridEditFinder = find.descendant(
          of: find.byType(QuickCountGridTile),
          matching: find.byTooltip(l10n.stockCountEditCountLabel),
        );
        expect(tester.getSize(gridEditFinder).width, greaterThanOrEqualTo(44));
        expect(tester.getSize(gridEditFinder).height, greaterThanOrEqualTo(44));

        for (final label in ['-1', '+1', '+5']) {
          expect(
            tester.getSize(find.text(label).first).height,
            lessThanOrEqualTo(48),
          );
          final btnFinder = find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (w) => w is OutlinedButton || w is FilledButton,
            ),
          );
          expect(
            tester.getSize(btnFinder.first).height,
            greaterThanOrEqualTo(48),
            reason: 'Spotlight $label height',
          );
        }
        final spotlightMatch = find.descendant(
          of: find.byType(QuickCountSpotlightCard),
          matching: find.byTooltip(l10n.stockCountMatchExpected),
        );
        expect(tester.getSize(spotlightMatch).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(spotlightMatch).height, greaterThanOrEqualTo(48));

        // C) QuickCountBottomSheet numeric keypad keys >= 48dp
        await _pumpScreen(
          tester,
          child: Scaffold(
            body: QuickCountBottomSheet(
              item: varianceItem,
              activeUnit: StockCountUnitLevel.main,
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final keyLabel in ['1', '5', '9', 'C', '0']) {
          final inkWell = find.ancestor(
            of: find.text(keyLabel),
            matching: find.byType(InkWell),
          );
          expect(
            tester.getSize(inkWell.first).height,
            greaterThanOrEqualTo(48),
            reason: 'Keypad key $keyLabel height',
          );
        }
        final backspaceSemantics = find.bySemanticsLabel(
          l10n.stockCountBackspaceLabel,
        );
        expect(
          tester.getSize(backspaceSemantics).height,
          greaterThanOrEqualTo(48),
        );
      },
    );
  });

  group('3. Rebuild isolation, search focus preservation, & wide-mode behavior', () {
    testWidgets(
      'StockCountSessionScreen: item +1 update (same badge counts) & scroll do not rebuild StockSearchFilterBar, and search text is not clobbered while typing',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final updatedVariance = varianceItem.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 8),
          countedQty: 8,
        );
        when(
          () => repo.setItemCountedBreakdown(
            itemId: varianceItem.id,
            mainQty: 8,
            subQty: 0,
            analyticalQty: 0,
            notes: null,
            markUncounted: false,
          ),
        ).thenAnswer((_) async => updatedVariance);

        await _pumpScreen(
          tester,
          child: const StockCountSessionScreen(sessionId: 's1'),
        );
        await tester.pumpAndSettle();

        final barFinder = find.byType(
          StockSearchFilterBar<StockCountFilter, StockItemsSort>,
        );
        final barBefore = tester
            .widget<StockSearchFilterBar<StockCountFilter, StockItemsSort>>(
              barFinder,
            );

        // Focus search field and type 'Milk' (wait < 180ms so debounce hasn't fired yet).
        await tester.tap(find.byType(TextFormField));
        await tester.pump();
        await tester.enterText(find.byType(TextFormField), 'Milk');
        await tester.pump(const Duration(milliseconds: 50));

        // Tap +1 on varianceItem (counted 7 -> 8; total/counted/matched/discrepancy counts unchanged).
        final varianceTile = find.ancestor(
          of: find.text('Whole Milk 1L'),
          matching: find.byType(StockCountItemTile),
        );
        final plusBtn = find.descendant(
          of: varianceTile,
          matching: find.byTooltip(l10n.stockCountIncrementLabel),
        );
        await tester.tap(plusBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        final barAfterUpdate = tester
            .widget<StockSearchFilterBar<StockCountFilter, StockItemsSort>>(
              barFinder,
            );
        expect(identical(barAfterUpdate, barBefore), isTrue);

        // Search text typed by user must NOT be clobbered.
        expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField))
              .controller
              ?.text,
          'Milk',
        );

        // Wait for debounce to settle and verify scrolling does not rebuild StockSearchFilterBar.
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();
        final barAfterSearch = tester
            .widget<StockSearchFilterBar<StockCountFilter, StockItemsSort>>(
              barFinder,
            );

        await tester.drag(find.byType(ListView), const Offset(0, -100));
        await tester.pump();
        final barAfterScroll = tester
            .widget<StockSearchFilterBar<StockCountFilter, StockItemsSort>>(
              barFinder,
            );
        expect(identical(barAfterScroll, barAfterSearch), isTrue);
      },
    );

    testWidgets(
      'QuickStockCountScreen: tapping grid tile (+1) when badge counts unchanged does not rebuild StockSearchFilterBar and preserves typed search text',
      (tester) async {
        final updatedVariance = varianceItem.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 8),
          countedQty: 8,
        );
        when(
          () => repo.setItemCountedBreakdown(
            itemId: varianceItem.id,
            mainQty: 8,
            subQty: 0,
            analyticalQty: 0,
            notes: null,
            markUncounted: false,
          ),
        ).thenAnswer((_) async => updatedVariance);

        final detailBloc = _createDetailBloc(repo)
          ..add(const StockCountDetailLoadRequested('s1'));
        addTearDown(detailBloc.close);

        await _pumpScreen(
          tester,
          child: BlocProvider.value(
            value: detailBloc,
            child: const QuickStockCountScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final barFinder = find.byType(
          StockSearchFilterBar<StockCountFilter, StockItemsSort>,
        );
        final barBefore = tester
            .widget<StockSearchFilterBar<StockCountFilter, StockItemsSort>>(
              barFinder,
            );

        await tester.tap(find.byType(TextFormField));
        await tester.pump();
        await tester.enterText(find.byType(TextFormField), 'Whole');
        await tester.pump(const Duration(milliseconds: 40));

        await tester.tap(find.text('Whole Milk 1L'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        final barAfter = tester
            .widget<StockSearchFilterBar<StockCountFilter, StockItemsSort>>(
              barFinder,
            );
        expect(identical(barAfter, barBefore), isTrue);
        expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField))
              .controller
              ?.text,
          'Whole',
        );

        await tester.pump(const Duration(milliseconds: 220));
      },
    );

    testWidgets(
      'StockSessionsListScreen: selecting a session does not rebuild StockSearchFilterBar, RefreshIndicator awaits completer, and wide-mode tap opens detail pane',
      (tester) async {
        final loadGate = Completer<List<StockCountSession>>();
        var listCalls = 0;
        when(() => repo.listSessions()).thenAnswer((_) {
          listCalls++;
          if (listCalls == 1) {
            return Future.value([activeSession, completedSession]);
          }
          return loadGate.future;
        });

        await _pumpScreen(
          tester,
          size: const Size(900, 800),
          child: const StockSessionsListScreen(),
        );
        await tester.pumpAndSettle();

        final barFinder = find.byType(
          StockSearchFilterBar<StockSessionsFilter, StockSessionsSort>,
        );
        final barBefore = tester
            .widget<
              StockSearchFilterBar<StockSessionsFilter, StockSessionsSort>
            >(
              barFinder,
            );

        // Long-press session to toggle selection mode -> StockSearchFilterBar must NOT rebuild.
        await tester.longPress(find.text('Warehouse Main Audit'));
        await tester.pumpAndSettle();
        final barAfterSelect = tester
            .widget<
              StockSearchFilterBar<StockSessionsFilter, StockSessionsSort>
            >(
              barFinder,
            );
        expect(identical(barAfterSelect, barBefore), isTrue);

        // Exit selection mode and verify wide-mode tap embeds StockCountSessionScreen.
        final l10n = lookupAppLocalizations(const Locale('en'));
        await tester.tap(find.byTooltip(l10n.commonCancel));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Warehouse Main Audit'));
        await tester.pumpAndSettle();
        expect(find.byType(StockCountSessionScreen), findsOneWidget);

        // Trigger RefreshIndicator.onRefresh -> stays active until loadGate completes.
        final refresh = tester.widget<RefreshIndicator>(
          find.byType(RefreshIndicator),
        );
        var refreshCompleted = false;
        final refreshFuture = refresh.onRefresh().then((_) {
          refreshCompleted = true;
        });
        await tester.pump();
        expect(refreshCompleted, isFalse);

        loadGate.complete([activeSession, completedSession]);
        await refreshFuture;
        await tester.pumpAndSettle();
        expect(refreshCompleted, isTrue);
      },
    );

    testWidgets(
      'StockComparisonScreen: toggling isResolving preserves cached filteredRows and does not rebuild StockSearchFilterBar',
      (tester) async {
        final updateGate = Completer<StockCountItem>();
        when(
          () => repo.setItemCountedBreakdown(
            itemId: 's2-i2',
            mainQty: 7,
            subQty: 0,
            analyticalQty: 0,
            notes: null,
            markUncounted: false,
          ),
        ).thenAnswer((_) => updateGate.future);

        await _pumpScreen(
          tester,
          child: const StockComparisonScreen(
            sessionIdA: 's1',
            sessionIdB: 's2',
          ),
        );
        await tester.pumpAndSettle();

        final barFinder = find.byType(
          StockSearchFilterBar<StockComparisonFilter, StockComparisonSort>,
        );
        final barBefore = tester
            .widget<
              StockSearchFilterBar<StockComparisonFilter, StockComparisonSort>
            >(
              barFinder,
            );

        final cubit = tester.element(barFinder).read<StockComparisonCubit>();
        final stateBefore = cubit.state as StockComparisonLoaded;
        final rowsBefore = stateBefore.filteredRows;

        final l10n = lookupAppLocalizations(const Locale('en'));
        await tester.tap(find.text(l10n.stockCountResolveAcceptA));
        await tester.pump();

        final stateResolving = cubit.state as StockComparisonLoaded;
        expect(stateResolving.isResolving, isTrue);
        expect(identical(stateResolving.filteredRows, rowsBefore), isTrue);

        final barDuringResolve = tester
            .widget<
              StockSearchFilterBar<StockComparisonFilter, StockComparisonSort>
            >(
              barFinder,
            );
        expect(identical(barDuringResolve, barBefore), isTrue);

        updateGate.complete(
          varianceItem.copyWith(
            id: 's2-i2',
            sessionId: 's2',
            countedBreakdown: const StockQuantityBreakdown(main: 7),
            countedQty: 7,
          ),
        );
        await tester.pumpAndSettle();
      },
    );
  });

  group('4. Usability & completed-session guards', () {
    testWidgets(
      '_SessionFormBottomSheet shows validation messages when submitted empty',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        await _pumpScreen(tester, child: const StockSessionsListScreen());
        await tester.pumpAndSettle();

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        // Tap confirm button inside the modal bottom sheet without filling fields.
        await tester.tap(find.text(l10n.stockCountNewSession).last);
        await tester.pumpAndSettle();

        expect(find.text(l10n.stockCountSessionTitleRequired), findsOneWidget);
        expect(find.text(l10n.stockCountWarehouseRequired), findsOneWidget);
        verifyNever(() => repo.createSession(any()));
      },
    );

    testWidgets(
      '_AddItemBottomSheet shows validation messages when submitted empty',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        await _pumpScreen(
          tester,
          child: const StockCountSessionScreen(sessionId: 's1'),
        );
        await tester.pumpAndSettle();

        // Open speed-dial FAB and tap Add Item.
        await tester.tap(find.byTooltip(l10n.stockCountScanSingle));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.stockCountAddItem));
        await tester.pumpAndSettle();

        // Submit empty form.
        await tester.tap(find.text(l10n.stockCountAddItem).last);
        await tester.pumpAndSettle();

        expect(
          find.text(l10n.stockCountItemRequiredFields),
          findsNWidgets(3),
        );
        verifyNever(() => repo.upsertItem(any()));
      },
    );

    testWidgets(
      '_LinkBarcodeBottomSheet queries StockCountDetailBloc.searchItemsForLinking across full session',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final offPageItem = StockCountItem(
          id: 'i99',
          sessionId: 's1',
          sku: 'SKU-999',
          barcode: '999999',
          name: 'OffPage Saffron',
          updatedAt: now,
        );

        when(
          () => repo.recordCountByBarcode(
            sessionId: 's1',
            barcode: 'NEW-BAR-777',
            delta: 1,
            unit: StockCountUnitLevel.main,
          ),
        ).thenAnswer((_) async => null);
        when(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: 'Saffron',
            filter: StockItemsFilter.all,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: 50,
          ),
        ).thenAnswer(
          (_) async => StockItemsPage(
            items: [offPageItem],
            totalMatching: 1,
            hasMore: false,
          ),
        );
        when(
          () => repo.linkBarcodeToItem(
            itemId: 'i99',
            barcode: 'NEW-BAR-777',
          ),
        ).thenAnswer((_) async => offPageItem.copyWith(barcode: 'NEW-BAR-777'));

        await _pumpScreen(
          tester,
          child: const StockCountSessionScreen(sessionId: 's1'),
        );
        await tester.pumpAndSettle();

        final detailBloc = tester
            .element(
              find.byType(
                StockSearchFilterBar<StockCountFilter, StockItemsSort>,
              ),
            )
            .read<StockCountDetailBloc>();
        detailBloc.add(const StockCountBarcodeScanned('NEW-BAR-777'));
        await tester.pumpAndSettle();

        // Unknown barcode sheet -> tap "Link to existing item".
        await tester.tap(find.text(l10n.stockCountUnknownSearchLink));
        await tester.pumpAndSettle();

        // Enter query in _LinkBarcodeBottomSheet's AppSearchField (last TextFormField).
        await tester.enterText(find.byType(TextFormField).last, 'Saffron');
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();

        verify(
          () => repo.listItemsPage(
            sessionId: 's1',
            query: 'Saffron',
            filter: StockItemsFilter.all,
            sort: StockItemsSort.nameAsc,
            offset: 0,
            limit: 50,
          ),
        ).called(1);

        expect(find.text('OffPage Saffron'), findsOneWidget);
        await tester.tap(find.text('OffPage Saffron'));
        await tester.pumpAndSettle();

        verify(
          () => repo.linkBarcodeToItem(
            itemId: 'i99',
            barcode: 'NEW-BAR-777',
          ),
        ).called(1);
      },
    );

    testWidgets(
      'completed session disables Quick Mode, Scan Batch, Inline Scanner, and Finalize actions',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));

        // 1) StockCountSessionScreen for completed session 's2'
        await _pumpScreen(
          tester,
          child: const StockCountSessionScreen(sessionId: 's2'),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip(l10n.stockCountQuickMode), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.text(l10n.stockCountSessionLockedHint), findsOneWidget);

        // 2) QuickStockCountScreen for completed session 's2'
        final completedBloc = _createDetailBloc(repo)
          ..add(const StockCountDetailLoadRequested('s2'));
        addTearDown(completedBloc.close);

        await _pumpScreen(
          tester,
          child: BlocProvider.value(
            value: completedBloc,
            child: const QuickStockCountScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final inlineScannerBtn = tester.widget<IconButton>(
          find
              .ancestor(
                of: find.byTooltip(l10n.stockCountInlineScanner),
                matching: find.byType(IconButton),
              )
              .first,
        );
        expect(inlineScannerBtn.onPressed, isNull);
        expect(find.text(l10n.stockCountScanBatch), findsNothing);
        expect(find.byTooltip(l10n.stockCountFinalize), findsNothing);
        expect(find.text(l10n.stockCountSessionLockedHint), findsOneWidget);
      },
    );
  });
}
