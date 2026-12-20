import 'dart:async';

import 'package:feature_stock_count/feature_stock_count.dart';
import 'package:feature_stock_count/src/domain/entities/stock_merge_compare.dart';
import 'package:feature_stock_count/src/domain/repositories/stock_count_repository.dart';
import 'package:feature_stock_count/src/domain/usecases/apply_batch_counts.dart';
import 'package:feature_stock_count/src/domain/usecases/compare_stock_sessions.dart';
import 'package:feature_stock_count/src/domain/usecases/create_session_from_comparison.dart';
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
import 'package:feature_stock_count/src/presentation/bloc/stock_comparison/stock_comparison_cubit.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_event.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_state.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_bloc.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_event.dart';
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_state.dart';
import 'package:feature_stock_count/src/presentation/services/stock_operation_task_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rev_sync/rev_sync.dart';

class _MockRepo extends Mock implements StockCountRepository {}

class _MockSyncController extends Mock implements StockCountSyncController {}

class _FakeCreateSessionInput extends Fake implements CreateStockSessionInput {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeCreateSessionInput());
  });

  tearDown(StockOperationTaskManager.instance.clearAll);
  final now = DateTime(2026);
  final session1 = StockCountSession(
    id: 's1',
    title: 'Main Audit',
    warehouseName: 'WH-A',
    status: StockCountStatus.inProgress,
    createdAt: now,
    updatedAt: now,
    totalItems: 2,
    countedItems: 0,
  );
  final session2 = StockCountSession(
    id: 's2',
    title: 'Blind B',
    warehouseName: 'WH-A',
    status: StockCountStatus.inProgress,
    createdAt: now,
    updatedAt: now,
    totalItems: 2,
    countedItems: 1,
  );
  final item1 = StockCountItem(
    id: 'i1',
    sessionId: 's1',
    sku: 'SKU-1',
    barcode: '111',
    name: 'Milk',
    subUnitFactor: 24,
    analyticalUnitFactor: 1,
    expectedBreakdown: const StockQuantityBreakdown(main: 5),
    expectedQty: 5,
    updatedAt: now,
  );

  setUpAll(() {
    registerFallbackValue(StockItemsFilter.all);
    registerFallbackValue(StockItemsSort.nameAsc);
    registerFallbackValue(
      const StockCountItemInput(
        sessionId: 's1',
        sku: 'SKU',
        barcode: '111',
        name: 'Item',
      ),
    );
  });

  group('StockSessionsBloc', () {
    late _MockRepo repo;
    late _MockSyncController sync;
    late StreamController<SyncStatus> syncStreamCtrl;

    setUp(() {
      repo = _MockRepo();
      sync = _MockSyncController();
      syncStreamCtrl = StreamController<SyncStatus>.broadcast();
      when(() => sync.statusStream).thenAnswer((_) => syncStreamCtrl.stream);
      when(() => sync.statusNow).thenReturn(SyncStatus.idle);
      when(
        () => repo.listSessions(),
      ).thenAnswer((_) async => [session1, session2]);
      when(() => repo.deleteSession(any())).thenAnswer((_) async {});
    });

    tearDown(() async {
      await syncStreamCtrl.close();
    });

    StockSessionsBloc buildBloc() => StockSessionsBloc(
      ListStockSessionsUseCase(repo),
      CreateStockSessionUseCase(repo),
      DeleteStockSessionUseCase(repo),
      MergeStockSessionsUseCase(repo),
      sync,
    );

    test(
      'excludes pending-deleted session during reload and flushes on close',
      () async {
        final bloc = buildBloc();
        bloc.add(const StockSessionsLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect((bloc.state as StockSessionsLoaded).sessions.length, 2);

        bloc.add(const StockSessionDeleted('s1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect((bloc.state as StockSessionsLoaded).sessions.map((s) => s.id), [
          's2',
        ]);

        // Reload while undo window is open must not resurrect 's1'
        bloc.add(const StockSessionsLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect((bloc.state as StockSessionsLoaded).sessions.map((s) => s.id), [
          's2',
        ]);

        verifyNever(() => repo.deleteSession('s1'));
        await bloc.close();
        verify(() => repo.deleteSession('s1')).called(1);
      },
    );

    test('restores session on StockSessionDeleteUndone', () async {
      final bloc = buildBloc();
      bloc.add(const StockSessionsLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(const StockSessionDeleted('s1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as StockSessionsLoaded).sessions.length, 1);

      bloc.add(const StockSessionDeleteUndone());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as StockSessionsLoaded).sessions.length, 2);

      await bloc.close();
      verifyNever(() => repo.deleteSession('s1'));
    });

    test('auto-reloads when sync transitions syncing -> idle', () async {
      final bloc = buildBloc();
      bloc.add(const StockSessionsLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      syncStreamCtrl.add(SyncStatus.syncing);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      syncStreamCtrl.add(SyncStatus.idle);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      verify(() => repo.listSessions()).called(greaterThanOrEqualTo(2));
      await bloc.close();
    });

    test('sorts visibleSessions by titleAsc and discrepanciesDesc', () async {
      final bloc = buildBloc();
      bloc.add(const StockSessionsLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(const StockSessionsSortChanged(StockSessionsSort.titleAsc));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(
        (bloc.state as StockSessionsLoaded).visibleSessions.map((s) => s.id),
        ['s2', 's1'], // 'Blind B' before 'Main Audit'
      );

      await bloc.close();
    });
  });

  group('StockCountDetailBloc', () {
    late _MockRepo repo;

    setUp(() {
      repo = _MockRepo();
      when(() => repo.getSession('s1')).thenAnswer((_) async => session1);
      when(
        () => repo.listItemsPage(
          sessionId: 's1',
          query: any(named: 'query'),
          filter: any(named: 'filter'),
          positiveExpectedOnly: any(named: 'positiveExpectedOnly'),
          includeTotalCount: any(named: 'includeTotalCount'),
          sort: any(named: 'sort'),
          offset: any(named: 'offset'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => StockItemsPage(
          items: [item1],
          totalMatching: 1,
          hasMore: false,
        ),
      );
    });

    StockCountDetailBloc buildDetailBloc() => StockCountDetailBloc(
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

    test('optimistic qty update rolls back on repository failure', () async {
      when(
        () => repo.setItemCountedBreakdown(
          itemId: 'i1',
          mainQty: 3,
          subQty: 0,
          analyticalQty: 0,
          notes: null,
          markUncounted: false,
        ),
      ).thenThrow(StateError('db error'));

      final bloc = buildDetailBloc();
      bloc.add(const StockCountDetailLoadRequested('s1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const StockCountItemQtyUpdated(itemId: 'i1', mainQty: 3));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final loaded = bloc.state as StockCountDetailLoaded;
      expect(loaded.items.first.isCounted, false);
      expect(loaded.items.first.countedBreakdown.main, 0);
      expect(loaded.effect, isA<StockCountDetailErrorEffect>());
      await bloc.close();
    });

    test('match + undo restores uncounted state with markUncounted', () async {
      final matched = item1.copyWith(
        countedBreakdown: const StockQuantityBreakdown(main: 5),
        countedQty: 5,
        isCounted: true,
      );
      when(
        () => repo.setItemCountedBreakdown(
          itemId: 'i1',
          mainQty: 5,
          subQty: 0,
          analyticalQty: 0,
          notes: null,
          markUncounted: false,
        ),
      ).thenAnswer((_) async => matched);
      when(
        () => repo.setItemCountedBreakdown(
          itemId: 'i1',
          mainQty: 0,
          subQty: 0,
          analyticalQty: 0,
          notes: '',
          markUncounted: true,
        ),
      ).thenAnswer((_) async => item1);

      final bloc = buildDetailBloc();
      bloc.add(const StockCountDetailLoadRequested('s1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const StockCountItemMatchedExpected('i1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const StockCountLastActionUndone());
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final loaded = bloc.state as StockCountDetailLoaded;
      expect(loaded.items.first.isCounted, false);
      verify(
        () => repo.setItemCountedBreakdown(
          itemId: 'i1',
          mainQty: 0,
          subQty: 0,
          analyticalQty: 0,
          notes: '',
          markUncounted: true,
        ),
      ).called(1);
      await bloc.close();
    });

    test('finalize emits StockCountFinalizedEffect after completion', () async {
      final completed = session1.copyWith(status: StockCountStatus.completed);
      var finalized = false;
      when(() => repo.finalizeSession('s1')).thenAnswer((_) async {
        finalized = true;
        return completed;
      });
      when(
        () => repo.getSession('s1'),
      ).thenAnswer((_) async => finalized ? completed : session1);

      final bloc = buildDetailBloc();
      bloc.add(const StockCountDetailLoadRequested('s1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const StockCountSessionFinalized());
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final loaded = bloc.state as StockCountDetailLoaded;
      expect(loaded.session.isCompleted, true);
      expect(loaded.effect, isA<StockCountFinalizedEffect>());
      await bloc.close();
    });
  });

  group('StockComparisonCubit', () {
    test(
      'rejects conflict resolution when target session is finalized',
      () async {
        final repo = _MockRepo();
        final finalizedB = session2.copyWith(
          status: StockCountStatus.completed,
        );
        final itemA = item1.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 5),
          isCounted: true,
        );
        final itemB = item1.copyWith(
          id: 'i2',
          sessionId: 's2',
          countedBreakdown: const StockQuantityBreakdown(main: 3),
          isCounted: true,
        );

        when(() => repo.getSession('s1')).thenAnswer((_) async => session1);
        when(() => repo.getSession('s2')).thenAnswer((_) async => finalizedB);
        when(() => repo.listItems('s1')).thenAnswer((_) async => [itemA]);
        when(() => repo.listItems('s2')).thenAnswer((_) async => [itemB]);

        final cubit = StockComparisonCubit(
          CompareStockSessionsUseCase(repo),
          SetItemCountedQtyUseCase(repo),
          CreateSessionFromComparisonUseCase(repo),
        );
        await cubit.load('s1', 's2');
        final loaded = cubit.state as StockComparisonLoaded;
        await cubit.resolveConflict(
          row: loaded.report.rows.first,
          choice: ComparisonResolution.acceptA,
        );

        final after = cubit.state as StockComparisonLoaded;
        expect(after.effect, isA<StockComparisonErrorEffect>());
        verifyNever(
          () => repo.setItemCountedBreakdown(
            itemId: any(named: 'itemId'),
            mainQty: any(named: 'mainQty'),
            subQty: any(named: 'subQty'),
            analyticalQty: any(named: 'analyticalQty'),
            notes: any(named: 'notes'),
            markUncounted: any(named: 'markUncounted'),
          ),
        );
        await cubit.close();
      },
    );

    test(
      'emits StockComparisonLoading with progress phases before loaded',
      () async {
        final repo = _MockRepo();
        when(() => repo.getSession('s1')).thenAnswer((_) async => session1);
        when(() => repo.getSession('s2')).thenAnswer((_) async => session2);
        when(() => repo.listItems('s1')).thenAnswer((_) async => [item1]);
        when(() => repo.listItems('s2')).thenAnswer((_) async => [item1]);

        final cubit = StockComparisonCubit(
          CompareStockSessionsUseCase(repo),
          SetItemCountedQtyUseCase(repo),
          CreateSessionFromComparisonUseCase(repo),
        );
        final loadingPhases = <StockOperationPhase?>[];
        final sub = cubit.stream.listen((s) {
          if (s is StockComparisonLoading) {
            loadingPhases.add(s.progress?.phase);
          }
        });

        await cubit.load('s1', 's2');
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();

        expect(loadingPhases, contains(StockOperationPhase.reading));
        expect(cubit.state, isA<StockComparisonLoaded>());
        await cubit.close();
      },
    );

    test(
      'creates a new session from resolved comparison with zero conflicts',
      () async {
        final repo = _MockRepo();
        final counted = item1.copyWith(
          countedBreakdown: const StockQuantityBreakdown(main: 5),
          isCounted: true,
        );
        when(() => repo.getSession('s1')).thenAnswer((_) async => session1);
        when(() => repo.getSession('s2')).thenAnswer((_) async => session2);
        when(() => repo.listItems('s1')).thenAnswer((_) async => [counted]);
        when(() => repo.listItems('s2')).thenAnswer((_) async => [counted]);
        final created = session1.copyWith(
          id: 'from-cmp-1',
          title: 'Resolved Audit',
        );
        when(() => repo.createSession(any())).thenAnswer((_) async => created);
        when(
          () => repo.importItems(
            sessionId: 'from-cmp-1',
            items: any(named: 'items'),
          ),
        ).thenAnswer((_) async => 1);
        when(
          () => repo.getSession('from-cmp-1'),
        ).thenAnswer((_) async => created);

        final cubit = StockComparisonCubit(
          CompareStockSessionsUseCase(repo),
          SetItemCountedQtyUseCase(repo),
          CreateSessionFromComparisonUseCase(repo),
        );
        await cubit.load('s1', 's2');
        await cubit.createSessionFromComparison(
          title: 'Resolved Audit',
          warehouseName: 'Main',
        );

        final after = cubit.state as StockComparisonLoaded;
        expect(after.effect, isA<StockComparisonSessionCreatedEffect>());
        verify(
          () => repo.importItems(
            sessionId: 'from-cmp-1',
            items: any(named: 'items'),
          ),
        ).called(1);
        await cubit.close();
      },
    );
  });

  group('StockSessionsBloc merge progress', () {
    test('emits isMerging=true with progress then isMerging=false', () async {
      final repo = _MockRepo();
      final syncCtrl = _MockSyncController();
      final streamCtrl = StreamController<SyncStatus>.broadcast();
      when(() => syncCtrl.statusStream).thenAnswer((_) => streamCtrl.stream);
      when(() => syncCtrl.statusNow).thenReturn(SyncStatus.idle);
      when(repo.listSessions).thenAnswer(
        (_) async => [session1, session2],
      );
      when(() => repo.getSession('s1')).thenAnswer((_) async => session1);
      when(() => repo.getSession('s2')).thenAnswer((_) async => session2);
      when(() => repo.listItems('s1')).thenAnswer((_) async => [item1]);
      when(() => repo.listItems('s2')).thenAnswer((_) async => [item1]);
      final merged = session1.copyWith(id: 'merged-1', title: 'Merged');
      when(
        () => repo.createSession(any()),
      ).thenAnswer((_) async => merged);
      when(
        () => repo.importItems(
          sessionId: 'merged-1',
          items: any(named: 'items'),
        ),
      ).thenAnswer((_) async => 1);
      when(() => repo.getSession('merged-1')).thenAnswer((_) async => merged);

      final bloc = StockSessionsBloc(
        ListStockSessionsUseCase(repo),
        CreateStockSessionUseCase(repo),
        DeleteStockSessionUseCase(repo),
        MergeStockSessionsUseCase(repo),
        syncCtrl,
      );
      final mergingFlags = <bool>[];
      final sub = bloc.stream.listen((s) {
        if (s is StockSessionsLoaded) {
          mergingFlags.add(s.isMerging);
        }
      });

      bloc.add(const StockSessionsLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const StockSessionSelectionToggled('s1'));
      bloc.add(const StockSessionSelectionToggled('s2'));
      bloc.add(
        const StockSessionsMerged(title: 'Merged', warehouseName: 'Main'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await sub.cancel();

      expect(mergingFlags, contains(true));
      expect((bloc.state as StockSessionsLoaded).isMerging, isFalse);
      expect((bloc.state as StockSessionsLoaded).sessions.first.id, 'merged-1');

      await bloc.close();
      await streamCtrl.close();
    });
  });
}
