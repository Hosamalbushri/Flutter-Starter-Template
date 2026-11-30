import 'package:architecture/architecture.dart';
import 'package:feature_home/feature_home.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../support.dart';

/// Repeatable micro-benchmark for the Home dashboard's two independent reads.
///
/// Run in the same environment before and after a change:
///
/// `flutter test test/performance/home_load_benchmark_test.dart`
///
/// The emitted `HOME_LOAD_WALL_US` value is observational; correctness is
/// asserted separately so slower CI machines do not fail an arbitrary budget.
void main() {
  test('measures the Home dashboard critical-path load duration', () async {
    final stats = MockBookmarkStatsReader();
    final collections = MockCollectionsReader();
    when(stats.call).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      return const Ok(BookmarkStats(total: 1));
    });
    when(collections.call).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      return const Ok([
        CollectionSummary(
          id: 'collection-1',
          name: 'Performance',
          icon: 'folder',
          color: 0xFF000000,
          itemCount: 1,
        ),
      ]);
    });
    final bloc = HomeBloc(stats, collections);
    addTearDown(bloc.close);

    final stopwatch = Stopwatch()..start();
    bloc.add(const HomeLoadRequested());
    await bloc.stream.firstWhere((state) => state.collections.isNotEmpty);
    stopwatch.stop();

    // Benchmark output is intentionally machine-readable for before/after
    // comparisons made by the performance audit.
    // ignore: avoid_print
    print('HOME_LOAD_WALL_US=${stopwatch.elapsedMicroseconds}');
    expect(bloc.state.totalBookmarks, 1);
    expect(bloc.state.collections, hasLength(1));
  });
}
