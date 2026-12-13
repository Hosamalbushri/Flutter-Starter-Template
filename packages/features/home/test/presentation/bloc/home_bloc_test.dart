import 'dart:async';

import 'package:architecture/architecture.dart';
import 'package:feature_home/feature_home.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';
import '../../support.dart';

void main() {
  group('HomeBloc', () {
    test('initial state is default', () async {
      final bloc = HomeBloc(MockDashboardDataReader());

      expect(bloc.state.totalItems, 0);
      expect(bloc.state.recentItemsCount, 0);
      expect(bloc.state.uniqueTags, 0);
      expect(bloc.state.recentItems, isEmpty);
      expect(bloc.state.categories, isEmpty);
      expect(bloc.state.isLoading, false);

      await bloc.close();
    });

    test('maps stats into state on load', () async {
      const stats = DashboardStats(
        totalItems: 5,
        recentItemsCount: 2,
        uniqueTags: 3,
        recentItems: [
          DashboardItem(
            id: '1',
            title: 'Flutter',
            subtitle: 'https://flutter.dev',
            tags: ['dev'],
          ),
        ],
      );
      final bloc = HomeBloc(_reader(const Ok(stats)));

      bloc.add(const HomeLoadRequested());
      await bloc.stream.firstWhere((state) => !state.isLoading);

      expect(bloc.state.totalItems, 5);
      expect(bloc.state.recentItemsCount, 2);
      expect(bloc.state.uniqueTags, 3);
      expect(bloc.state.recentItems.single.title, 'Flutter');

      await bloc.close();
    });

    test('handles empty stats', () async {
      final bloc = HomeBloc(_reader(const Ok(DashboardStats())));
      bloc.add(const HomeLoadRequested());
      await bloc.stream.firstWhere((state) => !state.isLoading);

      expect(bloc.state.totalItems, 0);
      expect(bloc.state.recentItems, isEmpty);

      await bloc.close();
    });

    test('stores failure when stats load fails', () async {
      const failure = UnknownFailure('Failed');
      final bloc = HomeBloc(_reader(const Err(failure)));

      bloc.add(const HomeLoadRequested());
      await bloc.stream.firstWhere((state) => !state.isLoading);

      expect(bloc.state.isLoading, false);
      expect(bloc.state.failure, failure);

      await bloc.close();
    });

    test('awaits dashboard read before completing load', () async {
      final statsCompleter = Completer<Result<DashboardStats>>();
      final reader = MockDashboardDataReader();
      when(reader.call).thenAnswer((_) => statsCompleter.future);
      final bloc = HomeBloc(reader);

      bloc.add(const HomeLoadRequested());
      await Future<void>.delayed(Duration.zero);

      verify(reader.call).called(1);

      statsCompleter.complete(const Ok(DashboardStats()));
      await bloc.stream.firstWhere((state) => !state.isLoading);
      await bloc.close();
    });

    test('skips redundant reload within cooldown unless forced', () async {
      final reader = _reader(const Ok(DashboardStats(totalItems: 3)));
      final bloc = HomeBloc(reader);

      bloc.add(const HomeLoadRequested());
      await bloc.stream.firstWhere((state) => state.totalItems == 3);
      verify(reader.call).called(1);

      // Non-forced reload within 30s cooldown should be ignored.
      bloc.add(const HomeLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verifyNever(reader.call);

      // Forced reload bypasses cooldown.
      bloc.add(const HomeLoadRequested(force: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(reader.call).called(1);

      await bloc.close();
    });
  });
}

MockDashboardDataReader _reader(Result<DashboardStats> result) {
  final reader = MockDashboardDataReader();
  when(reader.call).thenAnswer((_) async => result);
  return reader;
}
