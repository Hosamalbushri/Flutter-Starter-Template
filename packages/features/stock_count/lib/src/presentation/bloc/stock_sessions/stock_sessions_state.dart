import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_merge_compare.dart';
import 'stock_sessions_event.dart';

part 'stock_sessions_state.freezed.dart';

sealed class StockSessionsEffect {
  const StockSessionsEffect(this.id);

  final int id;
}

final class StockSessionsMergedEffect extends StockSessionsEffect {
  const StockSessionsMergedEffect(super.id, this.result);

  final StockCountMergeResult result;
}

final class StockSessionsUndoDeleteEffect extends StockSessionsEffect {
  const StockSessionsUndoDeleteEffect(super.id, this.sessionTitle);

  final String sessionTitle;
}

final class StockSessionsErrorEffect extends StockSessionsEffect {
  const StockSessionsErrorEffect(super.id, this.message);

  final String message;
}

@freezed
sealed class StockSessionsState with _$StockSessionsState {
  const StockSessionsState._();

  const factory StockSessionsState.initial() = StockSessionsInitial;
  const factory StockSessionsState.loading() = StockSessionsLoading;
  const factory StockSessionsState.loaded({
    required List<StockCountSession> sessions,
    @Default('') String searchQuery,
    @Default(StockSessionsFilter.all) StockSessionsFilter filter,
    @Default(StockSessionsSort.recentFirst) StockSessionsSort sort,
    @Default(<String>{}) Set<String> selectedSessionIds,
    @Default(SyncStatus.idle) SyncStatus syncStatus,
    @Default(false) bool isQuerying,
    @Default(false) bool isMerging,
    @Default(null) StockOperationProgress? mergeProgress,
    @Default(null) List<StockCountSession>? cachedVisibleSessions,
    @Default(null) int? cachedActiveCount,
    @Default(null) int? cachedCompletedCount,
    StockSessionsEffect? effect,
  }) = StockSessionsLoaded;
  const factory StockSessionsState.failure(String message) =
      StockSessionsFailure;
}

extension StockSessionsLoadedX on StockSessionsLoaded {
  bool get isSyncing => syncStatus == SyncStatus.syncing;

  bool get isSelectionMode => selectedSessionIds.isNotEmpty;

  List<StockCountSession> get visibleSessions =>
      cachedVisibleSessions ??
      computeVisibleStockSessions(
        sessions: sessions,
        searchQuery: searchQuery,
        filter: filter,
        sort: sort,
      );

  int get activeCount {
    if (cachedActiveCount != null) return cachedActiveCount!;
    var count = 0;
    for (final s in sessions) {
      if (!s.isCompleted) count++;
    }
    return count;
  }

  int get completedCount {
    if (cachedCompletedCount != null) return cachedCompletedCount!;
    var count = 0;
    for (final s in sessions) {
      if (s.isCompleted) count++;
    }
    return count;
  }
}

List<StockCountSession> computeVisibleStockSessions({
  required List<StockCountSession> sessions,
  required String searchQuery,
  required StockSessionsFilter filter,
  required StockSessionsSort sort,
}) {
  final q = searchQuery.trim().toLowerCase();
  final filtered = sessions.where((s) {
    final matchesFilter = switch (filter) {
      StockSessionsFilter.all => true,
      StockSessionsFilter.active => !s.isCompleted,
      StockSessionsFilter.completed => s.isCompleted,
    };
    if (!matchesFilter) return false;
    if (q.isEmpty) return true;
    return s.title.toLowerCase().contains(q) ||
        s.warehouseName.toLowerCase().contains(q);
  }).toList();

  switch (sort) {
    case StockSessionsSort.recentFirst:
      filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    case StockSessionsSort.titleAsc:
      final keyed = [
        for (final s in filtered) (session: s, titleKey: s.title.toLowerCase()),
      ]..sort((a, b) => a.titleKey.compareTo(b.titleKey));
      return List<StockCountSession>.unmodifiable([
        for (final entry in keyed) entry.session,
      ]);
    case StockSessionsSort.progressDesc:
      filtered.sort((a, b) {
        final pa = a.totalItems == 0 ? 0.0 : a.countedItems / a.totalItems;
        final pb = b.totalItems == 0 ? 0.0 : b.countedItems / b.totalItems;
        return pb.compareTo(pa);
      });
    case StockSessionsSort.discrepanciesDesc:
      filtered.sort(
        (a, b) => b.discrepancyItems.compareTo(a.discrepancyItems),
      );
  }
  return List<StockCountSession>.unmodifiable(filtered);
}
