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
    @Default(<String>{}) Set<String> selectedSessionIds,
    @Default(SyncStatus.idle) SyncStatus syncStatus,
    StockSessionsEffect? effect,
  }) = StockSessionsLoaded;
  const factory StockSessionsState.failure(String message) =
      StockSessionsFailure;
}

extension StockSessionsLoadedX on StockSessionsLoaded {
  bool get isSyncing => syncStatus == SyncStatus.syncing;

  bool get isSelectionMode => selectedSessionIds.isNotEmpty;

  List<StockCountSession> get visibleSessions {
    final q = searchQuery.trim().toLowerCase();
    return sessions
        .where((s) {
          final matchesFilter = switch (filter) {
            StockSessionsFilter.all => true,
            StockSessionsFilter.active => !s.isCompleted,
            StockSessionsFilter.completed => s.isCompleted,
          };
          if (!matchesFilter) return false;
          if (q.isEmpty) return true;
          return s.title.toLowerCase().contains(q) ||
              s.warehouseName.toLowerCase().contains(q);
        })
        .toList(growable: false);
  }
}
