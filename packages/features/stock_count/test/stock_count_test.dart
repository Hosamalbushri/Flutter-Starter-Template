import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:feature_stock_count/feature_stock_count.dart';
import 'package:feature_stock_count/src/domain/entities/stock_merge_compare.dart';
import 'package:feature_stock_count/src/domain/repositories/stock_count_repository.dart';
import 'package:feature_stock_count/src/domain/usecases/compare_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/create_stock_session.dart';
import 'package:feature_stock_count/src/domain/usecases/merge_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/record_item_count.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockStockCountRepository extends Mock implements StockCountRepository {}

void main() {
  group('StockQuantityBreakdown', () {
    test('carries analytical -> sub -> main using pack factors', () {
      const input = StockQuantityBreakdown(main: 5, sub: 23, analytical: 26);
      final normalized = input.normalize(subFactor: 24, analyticalFactor: 24);
      // 26 analytical -> +1 sub, 2 analytical (sub becomes 24 -> +1 main, 0 sub)
      expect(
        normalized,
        const StockQuantityBreakdown(main: 6, sub: 0, analytical: 2),
      );
    });

    test('converts 24 analytical to 1 sub and 24 sub to 1 main', () {
      const input1 = StockQuantityBreakdown(analytical: 24);
      expect(
        input1.normalize(subFactor: 24, analyticalFactor: 24),
        const StockQuantityBreakdown(main: 0, sub: 1, analytical: 0),
      );

      const input2 = StockQuantityBreakdown(sub: 24);
      expect(
        input2.normalize(subFactor: 24, analyticalFactor: 24),
        const StockQuantityBreakdown(main: 1, sub: 0, analytical: 0),
      );
    });

    test('computes signed variance breakdown across tiers', () {
      const expected = StockQuantityBreakdown(main: 5);
      const counted = StockQuantityBreakdown(main: 4, sub: 23, analytical: 20);
      final diffUnits =
          counted.toTotalSmallestUnits(subFactor: 24, analyticalFactor: 24) -
          expected.toTotalSmallestUnits(subFactor: 24, analyticalFactor: 24);
      expect(diffUnits, -4);
      expect(
        StockQuantityBreakdown.fromTotalSmallestUnits(
          diffUnits,
          subFactor: 24,
          analyticalFactor: 24,
        ),
        const StockQuantityBreakdown(main: 0, sub: 0, analytical: -4),
      );
    });
  });

  group('StockCountItem variance', () {
    final now = DateTime(2026);

    test('computes uncounted, matched, surplus, and shortage', () {
      final uncounted = StockCountItem(
        id: '1',
        sessionId: 's1',
        sku: 'SKU-1',
        barcode: '111',
        name: 'Item 1',
        subUnitFactor: 24,
        analyticalUnitFactor: 24,
        expectedBreakdown: const StockQuantityBreakdown(main: 5),
        expectedQty: 5,
        countedQty: 0,
        isCounted: false,
        updatedAt: now,
      );
      expect(uncounted.varianceKind, StockVarianceKind.uncounted);

      final matched = uncounted.copyWith(
        countedBreakdown: const StockQuantityBreakdown(main: 5),
        countedQty: 5,
        isCounted: true,
      );
      expect(matched.varianceTotalUnits, 0);
      expect(matched.varianceKind, StockVarianceKind.matched);

      final surplus = uncounted.copyWith(
        countedBreakdown: const StockQuantityBreakdown(main: 5, sub: 2),
        countedQty: 5 + (2 / 24),
        isCounted: true,
      );
      expect(surplus.varianceBreakdown, const StockQuantityBreakdown(sub: 2));
      expect(surplus.varianceKind, StockVarianceKind.surplus);

      final shortage = uncounted.copyWith(
        countedBreakdown: const StockQuantityBreakdown(main: 4),
        countedQty: 4,
        isCounted: true,
      );
      expect(
        shortage.varianceBreakdown,
        const StockQuantityBreakdown(main: -1),
      );
      expect(shortage.varianceKind, StockVarianceKind.shortage);
    });
  });

  group('CreateStockSessionUseCase', () {
    late _MockStockCountRepository repo;
    late CreateStockSessionUseCase useCase;

    setUp(() {
      repo = _MockStockCountRepository();
      useCase = CreateStockSessionUseCase(repo);
    });

    test('rejects empty title or warehouse', () async {
      final res1 = await useCase(
        const CreateStockSessionInput(title: '  ', warehouseName: 'Main'),
      );
      expect(res1, isA<Err<StockCountSession>>());

      final res2 = await useCase(
        const CreateStockSessionInput(title: 'Q4', warehouseName: ''),
      );
      expect(res2, isA<Err<StockCountSession>>());
    });
  });

  group('RecordItemCountUseCase', () {
    test('rejects empty barcode', () async {
      final repo = _MockStockCountRepository();
      final useCase = RecordItemCountUseCase(repo);
      final res = await useCase(
        const RecordBarcodeCountParams(sessionId: 's1', barcode: '   '),
      );
      expect(res, isA<Err<StockCountItem?>>());
    });
  });

  group('filterStockCountItems', () {
    final now = DateTime(2026);
    final items = [
      StockCountItem(
        id: '1',
        sessionId: 's1',
        sku: 'SKU-A',
        barcode: '1001',
        name: 'Apple',
        expectedBreakdown: const StockQuantityBreakdown(main: 5),
        countedBreakdown: const StockQuantityBreakdown(main: 5),
        expectedQty: 5,
        countedQty: 5,
        isCounted: true,
        updatedAt: now,
      ),
      StockCountItem(
        id: '2',
        sessionId: 's1',
        sku: 'SKU-B',
        barcode: '1002',
        name: 'Banana',
        expectedBreakdown: const StockQuantityBreakdown(main: 10),
        countedBreakdown: const StockQuantityBreakdown(main: 8),
        expectedQty: 10,
        countedQty: 8,
        isCounted: true,
        updatedAt: now,
      ),
    ];

    test('filters by variance and search query', () {
      expect(
        filterStockCountItems(
          items,
          filter: StockCountFilter.variance,
          query: '',
        ).map((e) => e.id),
        ['2'],
      );
      expect(
        filterStockCountItems(
          items,
          filter: StockCountFilter.all,
          query: '1001',
        ).map((e) => e.id),
        ['1'],
      );
    });
  });

  group('MergeStockSessionsUseCase & CompareStockSessionsUseCase', () {
    final now = DateTime(2026);
    final sessionA = StockCountSession(
      id: 'sa',
      title: 'Counter A',
      warehouseName: 'Main WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );
    final sessionB = StockCountSession(
      id: 'sb',
      title: 'Counter B',
      warehouseName: 'Main WH',
      status: StockCountStatus.inProgress,
      createdAt: now,
      updatedAt: now,
    );

    test(
      'merges overlapping items with 3-tier UOM carry-over without duplicating expected',
      () async {
        final repo = _MockStockCountRepository();
        final useCase = MergeStockSessionsUseCase(repo);

        when(() => repo.getSession('sa')).thenAnswer((_) async => sessionA);
        when(() => repo.getSession('sb')).thenAnswer((_) async => sessionB);
        when(() => repo.listItems('sa')).thenAnswer(
          (_) async => [
            StockCountItem(
              id: 'a1',
              sessionId: 'sa',
              sku: 'SKU-1',
              barcode: '111',
              name: 'Milk',
              subUnitFactor: 24,
              expectedBreakdown: const StockQuantityBreakdown(main: 20),
              countedBreakdown: const StockQuantityBreakdown(main: 10, sub: 15),
              isCounted: true,
              updatedAt: now,
            ),
          ],
        );
        when(() => repo.listItems('sb')).thenAnswer(
          (_) async => [
            StockCountItem(
              id: 'b1',
              sessionId: 'sb',
              sku: 'SKU-1',
              barcode: '111',
              name: 'Milk',
              subUnitFactor: 24,
              expectedBreakdown: const StockQuantityBreakdown(main: 20),
              countedBreakdown: const StockQuantityBreakdown(main: 5, sub: 12),
              isCounted: true,
              updatedAt: now,
            ),
            StockCountItem(
              id: 'b2',
              sessionId: 'sb',
              sku: 'SKU-2',
              barcode: '222',
              name: 'Juice',
              expectedBreakdown: const StockQuantityBreakdown(main: 4),
              countedBreakdown: const StockQuantityBreakdown(main: 4),
              isCounted: true,
              updatedAt: now,
            ),
          ],
        );

        registerFallbackValue(
          const CreateStockSessionInput(title: '', warehouseName: ''),
        );

        final mergedSession = sessionA.copyWith(id: 'sm', title: 'Merged');
        when(
          () => repo.createSession(any()),
        ).thenAnswer((_) async => mergedSession);
        when(
          () => repo.getSession('sm'),
        ).thenAnswer((_) async => mergedSession);
        List<StockCountItemInput>? capturedItems;
        when(
          () => repo.importItems(
            sessionId: 'sm',
            items: any(named: 'items'),
          ),
        ).thenAnswer((inv) async {
          capturedItems =
              inv.namedArguments[#items] as List<StockCountItemInput>;
          return capturedItems!.length;
        });

        final res = await useCase(
          const MergeStockSessionsParams(
            sessionIds: ['sa', 'sb'],
            title: 'Merged',
            warehouseName: 'Main WH',
          ),
        );

        expect(res, isA<Ok<StockCountMergeResult>>());
        final value = (res as Ok<StockCountMergeResult>).value;
        expect(value.overlappingItemsCount, 1);
        expect(value.totalMergedItems, 2);

        final milk = capturedItems!.firstWhere((i) => i.sku == 'SKU-1');
        // Expected remains 20 (not 40); counted: (10m+15s) + (5m+12s) = 16m + 3s
        expect(milk.expectedMainQty, 20);
        expect(milk.countedMainQty, 16);
        expect(milk.countedSubQty, 3);
      },
    );

    test(
      'compares two sessions and detects conflicts, matches, and single-sided items',
      () async {
        final repo = _MockStockCountRepository();
        final useCase = CompareStockSessionsUseCase(repo);

        when(() => repo.getSession('sa')).thenAnswer((_) async => sessionA);
        when(() => repo.getSession('sb')).thenAnswer((_) async => sessionB);
        when(() => repo.listItems('sa')).thenAnswer(
          (_) async => [
            StockCountItem(
              id: 'a1',
              sessionId: 'sa',
              sku: 'SKU-1',
              barcode: '111',
              name: 'Milk',
              countedBreakdown: const StockQuantityBreakdown(main: 10),
              isCounted: true,
              updatedAt: now,
            ),
            StockCountItem(
              id: 'a2',
              sessionId: 'sa',
              sku: 'SKU-2',
              barcode: '222',
              name: 'Tea',
              countedBreakdown: const StockQuantityBreakdown(main: 5),
              isCounted: true,
              updatedAt: now,
            ),
          ],
        );
        when(() => repo.listItems('sb')).thenAnswer(
          (_) async => [
            StockCountItem(
              id: 'b1',
              sessionId: 'sb',
              sku: 'SKU-1',
              barcode: '111',
              name: 'Milk',
              countedBreakdown: const StockQuantityBreakdown(main: 8),
              isCounted: true,
              updatedAt: now,
            ),
            StockCountItem(
              id: 'b2',
              sessionId: 'sb',
              sku: 'SKU-2',
              barcode: '222',
              name: 'Tea',
              countedBreakdown: const StockQuantityBreakdown(main: 5),
              isCounted: true,
              updatedAt: now,
            ),
            StockCountItem(
              id: 'b3',
              sessionId: 'sb',
              sku: 'SKU-3',
              barcode: '333',
              name: 'Coffee',
              countedBreakdown: const StockQuantityBreakdown(main: 2),
              isCounted: true,
              updatedAt: now,
            ),
          ],
        );

        final res = await useCase(
          const CompareStockSessionsParams(sessionIdA: 'sa', sessionIdB: 'sb'),
        );

        expect(res, isA<Ok<StockComparisonReport>>());
        final report = (res as Ok<StockComparisonReport>).value;
        expect(report.conflictCount, 1);
        expect(report.exactMatchCount, 1);
        expect(report.onlyInBCount, 1);
        expect(report.rows.first.sku, 'SKU-1');
        expect(report.rows.first.diffUnits, 2);
      },
    );
  });

  group('Regression fixes', () {
    test(
      'addToLevel borrows from higher tiers on negative delta and clamps at 0',
      () {
        const initial = StockQuantityBreakdown(main: 1);
        final afterSub = initial.addToLevel(
          -1,
          StockCountUnitLevel.sub,
          subFactor: 24,
          analyticalFactor: 24,
        );
        expect(afterSub, const StockQuantityBreakdown(main: 0, sub: 23));

        final clamped = afterSub.addToLevel(
          -2,
          StockCountUnitLevel.main,
          subFactor: 24,
          analyticalFactor: 24,
        );
        expect(clamped, const StockQuantityBreakdown());
      },
    );

    test('MergeStockSessionsUseCase rejects duplicate session IDs', () async {
      final repo = _MockStockCountRepository();
      final useCase = MergeStockSessionsUseCase(repo);
      final res = await useCase(
        const MergeStockSessionsParams(
          sessionIds: ['s1', 's1'],
          title: 'Merged',
          warehouseName: 'Main',
        ),
      );
      expect(res, isA<Err<StockCountMergeResult>>());
    });

    test(
      'RecordItemCountUseCase and SetItemCountedQtyUseCase validate bounds',
      () async {
        final repo = _MockStockCountRepository();
        final recordUseCase = RecordItemCountUseCase(repo);
        final nanRes = await recordUseCase(
          const RecordBarcodeCountParams(
            sessionId: 's1',
            barcode: '123',
            delta: double.nan,
          ),
        );
        expect(nanRes, isA<Err<StockCountItem?>>());

        final setUseCase = SetItemCountedQtyUseCase(repo);
        final overflowRes = await setUseCase(
          const SetItemCountParams(itemId: 'i1', mainQty: (1 << 30) + 1),
        );
        expect(overflowRes, isA<Err<StockCountItem>>());
      },
    );

    test(
      'StockCountImportDelegate skips duplicates on DuplicatePolicy.skip and clears targetSessionId',
      () async {
        final repo = _MockStockCountRepository();
        final now = DateTime(2026);
        when(() => repo.listItems('s1')).thenAnswer(
          (_) async => [
            StockCountItem(
              id: '1',
              sessionId: 's1',
              sku: 'SKU-1',
              barcode: '111',
              name: 'Existing',
              updatedAt: now,
            ),
          ],
        );
        when(
          () => repo.importItems(
            sessionId: 's1',
            items: any(named: 'items'),
          ),
        ).thenAnswer((inv) async {
          final items = inv.namedArguments[#items] as List<StockCountItemInput>;
          return items.length;
        });

        final delegate = StockCountImportDelegate(repo)..targetSessionId = 's1';
        final report = await delegate.executeImport(
          validRows: [
            DocumentRow(
              index: 0,
              cells: const {
                'sku': TextDocumentValue('SKU-1'),
                'barcode': TextDocumentValue('111'),
                'name': TextDocumentValue('Dup'),
              },
            ),
            DocumentRow(
              index: 1,
              cells: const {
                'sku': TextDocumentValue('SKU-2'),
                'barcode': TextDocumentValue('222'),
                'name': TextDocumentValue('New Item'),
              },
            ),
          ],
          duplicatePolicy: DuplicatePolicy.skip,
        );

        expect(report.duplicateCount, 1);
        expect(report.importedCount, 1);
        expect(report.failedCount, 0);
        expect(delegate.targetSessionId, isNull);
      },
    );
  });
}
