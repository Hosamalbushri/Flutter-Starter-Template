import 'dart:async';
import 'dart:math' as math;

import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_merge_compare.dart';
import '../../../domain/services/stock_count_sync_controller.dart';
import '../../../domain/usecases/create_stock_session.dart';
import '../../../domain/usecases/delete_stock_session.dart';
import '../../../domain/usecases/list_stock_sessions.dart';
import '../../../domain/usecases/merge_stock_sessions.dart';
import '../../services/stock_operation_task_manager.dart';
import 'stock_sessions_event.dart';
import 'stock_sessions_state.dart';

@injectable
class StockSessionsBloc extends Bloc<StockSessionsEvent, StockSessionsState> {
  StockSessionsBloc(
    this._listSessions,
    this._createSession,
    this._deleteSession,
    this._mergeSessions,
    this._syncController,
  ) : super(const StockSessionsState.initial()) {
    on<StockSessionsLoadRequested>(_onLoad, transformer: restartable());
    on<StockSessionsSearchChanged>(
      _onSearchChanged,
      transformer: restartable(),
    );
    on<StockSessionsFilterChanged>(_onFilterChanged);
    on<StockSessionsSortChanged>(_onSortChanged);
    on<StockSessionsResetFilters>(_onResetFilters);
    on<StockSessionCreated>(_onCreate, transformer: sequential());
    on<StockSessionDeleted>(_onDelete, transformer: sequential());
    on<StockSessionDeleteUndone>(_onDeleteUndone, transformer: sequential());
    on<StockSessionDeleteCommitted>(
      _onDeleteCommitted,
      transformer: sequential(),
    );
    on<StockSessionSelectionToggled>(_onSelectionToggled);
    on<StockSessionSelectionCleared>(_onSelectionCleared);
    on<StockSessionsMerged>(_onMerged, transformer: sequential());
    on<StockSessionsSyncRequested>(_onSync, transformer: droppable());
    on<StockSessionsSyncStatusUpdated>(_onSyncStatusUpdated);

    _syncSub = _syncController.statusStream.listen((status) {
      if (!isClosed) {
        add(StockSessionsSyncStatusUpdated(status));
      }
    });
  }

  static const Duration undoWindow = Duration(seconds: 5);

  final ListStockSessionsUseCase _listSessions;
  final CreateStockSessionUseCase _createSession;
  final DeleteStockSessionUseCase _deleteSession;
  final MergeStockSessionsUseCase _mergeSessions;
  final StockCountSyncController _syncController;

  StreamSubscription<SyncStatus>? _syncSub;
  int _effectSeq = 0;
  int _searchEpoch = 0;
  bool _isManualSyncInProgress = false;
  ({StockCountSession session, int index, Timer timer})? _pendingDelete;

  int _nextEffectId() => ++_effectSeq;

  ({int active, int completed}) _computeCounts(
    List<StockCountSession> sessions,
  ) {
    var active = 0;
    var completed = 0;
    for (final s in sessions) {
      if (s.isCompleted) {
        completed++;
      } else {
        active++;
      }
    }
    return (active: active, completed: completed);
  }

  StockSessionsLoaded _buildLoaded({
    required List<StockCountSession> sessions,
    String searchQuery = '',
    StockSessionsFilter filter = StockSessionsFilter.all,
    StockSessionsSort sort = StockSessionsSort.recentFirst,
    Set<String> selectedSessionIds = const <String>{},
    SyncStatus syncStatus = SyncStatus.idle,
    StockSessionsEffect? effect,
  }) {
    final counts = _computeCounts(sessions);
    return StockSessionsLoaded(
      sessions: sessions,
      searchQuery: searchQuery,
      filter: filter,
      sort: sort,
      selectedSessionIds: selectedSessionIds,
      syncStatus: syncStatus,
      cachedVisibleSessions: computeVisibleStockSessions(
        sessions: sessions,
        searchQuery: searchQuery,
        filter: filter,
        sort: sort,
      ),
      cachedActiveCount: counts.active,
      cachedCompletedCount: counts.completed,
      effect: effect,
    );
  }

  StockSessionsLoaded _updateLoaded(
    StockSessionsLoaded current, {
    List<StockCountSession>? sessions,
    String? searchQuery,
    StockSessionsFilter? filter,
    StockSessionsSort? sort,
    Set<String>? selectedSessionIds,
    SyncStatus? syncStatus,
    bool? isQuerying,
    bool? isMerging,
    StockOperationProgress? mergeProgress,
    StockSessionsEffect? effect,
  }) {
    final nextSessions = sessions ?? current.sessions;
    final nextQuery = searchQuery ?? current.searchQuery;
    final nextFilter = filter ?? current.filter;
    final nextSort = sort ?? current.sort;
    final sessionsChanged = sessions != null;
    final queryInputsChanged =
        sessionsChanged ||
        searchQuery != null ||
        filter != null ||
        sort != null;

    final int nextActive;
    final int nextCompleted;
    if (sessionsChanged ||
        current.cachedActiveCount == null ||
        current.cachedCompletedCount == null) {
      final counts = _computeCounts(nextSessions);
      nextActive = counts.active;
      nextCompleted = counts.completed;
    } else {
      nextActive = current.cachedActiveCount!;
      nextCompleted = current.cachedCompletedCount!;
    }

    final nextVisible =
        queryInputsChanged || current.cachedVisibleSessions == null
        ? computeVisibleStockSessions(
            sessions: nextSessions,
            searchQuery: nextQuery,
            filter: nextFilter,
            sort: nextSort,
          )
        : current.cachedVisibleSessions!;

    return current.copyWith(
      sessions: nextSessions,
      searchQuery: nextQuery,
      filter: nextFilter,
      sort: nextSort,
      selectedSessionIds: selectedSessionIds ?? current.selectedSessionIds,
      syncStatus: syncStatus ?? current.syncStatus,
      isQuerying: isQuerying ?? false,
      isMerging: isMerging ?? current.isMerging,
      mergeProgress: isMerging == false
          ? null
          : (mergeProgress ?? current.mergeProgress),
      cachedVisibleSessions: nextVisible,
      cachedActiveCount: nextActive,
      cachedCompletedCount: nextCompleted,
      effect: effect,
    );
  }

  List<StockCountSession> _filterPendingDelete(
    List<StockCountSession> sessions,
  ) {
    final pendingId = _pendingDelete?.session.id;
    if (pendingId == null) return sessions;
    return sessions.where((s) => s.id != pendingId).toList(growable: false);
  }

  Set<String> _pruneSelection(
    Set<String> selected,
    List<StockCountSession> sessions,
  ) {
    if (selected.isEmpty) return selected;
    final ids = {for (final s in sessions) s.id};
    return selected.where(ids.contains).toSet();
  }

  Future<void> _onLoad(
    StockSessionsLoadRequested event,
    Emitter<StockSessionsState> emit,
  ) async {
    try {
      final prev = state;
      if (prev is! StockSessionsLoaded) {
        emit(const StockSessionsState.loading());
      } else if (event.completer == null) {
        emit(prev.copyWith(isQuerying: true, effect: null));
      }
      final result = await _listSessions();
      if (emit.isDone) return;
      switch (result) {
        case Ok(:final value):
          final visible = _filterPendingDelete(value);
          if (prev is StockSessionsLoaded) {
            emit(
              _updateLoaded(
                prev,
                sessions: visible,
                selectedSessionIds: _pruneSelection(
                  prev.selectedSessionIds,
                  visible,
                ),
                syncStatus: _syncController.statusNow,
              ),
            );
          } else {
            emit(
              _buildLoaded(
                sessions: visible,
                syncStatus: _syncController.statusNow,
              ),
            );
          }
        case Err(:final failure):
          if (prev is StockSessionsLoaded) {
            emit(
              _updateLoaded(
                prev,
                effect: StockSessionsErrorEffect(
                  _nextEffectId(),
                  failure.message,
                ),
              ),
            );
          } else {
            emit(StockSessionsState.failure(failure.message));
          }
      }
    } finally {
      if (!(event.completer?.isCompleted ?? true)) {
        event.completer?.complete();
      }
    }
  }

  Future<void> _onSearchChanged(
    StockSessionsSearchChanged event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is! StockSessionsLoaded) return;
    final normalized = normalizeSearchDigits(event.query.trim());
    final effectiveQuery = normalized.length >= 2 ? normalized : '';
    if (effectiveQuery == current.searchQuery) return;
    final epoch = ++_searchEpoch;
    if (effectiveQuery.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (emit.isDone || _searchEpoch != epoch) return;
    }
    final latest = state;
    if (latest is! StockSessionsLoaded) return;
    if (effectiveQuery == latest.searchQuery) return;
    emit(_updateLoaded(latest, searchQuery: effectiveQuery));
  }

  Future<void> _onFilterChanged(
    StockSessionsFilterChanged event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is! StockSessionsLoaded || current.filter == event.filter) {
      return;
    }
    emit(
      current.copyWith(filter: event.filter, isQuerying: true, effect: null),
    );
    await Future<void>.delayed(Duration.zero);
    if (emit.isDone) return;
    final latest = state;
    if (latest is StockSessionsLoaded) {
      emit(_updateLoaded(latest, filter: event.filter, isQuerying: false));
    }
  }

  Future<void> _onSortChanged(
    StockSessionsSortChanged event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is! StockSessionsLoaded || current.sort == event.sort) {
      return;
    }
    emit(current.copyWith(sort: event.sort, isQuerying: true, effect: null));
    await Future<void>.delayed(Duration.zero);
    if (emit.isDone) return;
    final latest = state;
    if (latest is StockSessionsLoaded) {
      emit(_updateLoaded(latest, sort: event.sort, isQuerying: false));
    }
  }

  Future<void> _onResetFilters(
    StockSessionsResetFilters event,
    Emitter<StockSessionsState> emit,
  ) async {
    _searchEpoch++;
    final current = state;
    if (current is! StockSessionsLoaded) return;
    if (current.searchQuery.isEmpty &&
        current.filter == StockSessionsFilter.all &&
        current.sort == StockSessionsSort.recentFirst) {
      return;
    }
    emit(
      current.copyWith(
        searchQuery: '',
        filter: StockSessionsFilter.all,
        sort: StockSessionsSort.recentFirst,
        isQuerying: true,
        effect: null,
      ),
    );
    await Future<void>.delayed(Duration.zero);
    if (emit.isDone) return;
    final latest = state;
    if (latest is StockSessionsLoaded) {
      emit(
        _updateLoaded(
          latest,
          searchQuery: '',
          filter: StockSessionsFilter.all,
          sort: StockSessionsSort.recentFirst,
          isQuerying: false,
        ),
      );
    }
  }

  Future<void> _onCreate(
    StockSessionCreated event,
    Emitter<StockSessionsState> emit,
  ) async {
    final result = await _createSession(
      CreateStockSessionInput(
        title: event.title,
        warehouseName: event.warehouseName,
      ),
    );
    if (emit.isDone) return;
    switch (result) {
      case Ok(:final value):
        final current = state;
        if (current is StockSessionsLoaded) {
          emit(
            _updateLoaded(
              current,
              sessions: [value, ...current.sessions],
            ),
          );
        } else {
          add(const StockSessionsLoadRequested());
        }
      case Err(:final failure):
        final current = state;
        if (current is StockSessionsLoaded) {
          emit(
            _updateLoaded(
              current,
              effect: StockSessionsErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
        } else {
          emit(StockSessionsState.failure(failure.message));
        }
    }
  }

  Future<void> _onDelete(
    StockSessionDeleted event,
    Emitter<StockSessionsState> emit,
  ) async {
    if (_pendingDelete != null) {
      final previousPending = _pendingDelete!;
      _pendingDelete = null;
      previousPending.timer.cancel();
      await _deleteSession(previousPending.session.id);
    }

    final current = state;
    if (current is! StockSessionsLoaded) {
      await _deleteSession(event.sessionId);
      add(const StockSessionsLoadRequested());
      return;
    }

    final index = current.sessions.indexWhere((s) => s.id == event.sessionId);
    if (index == -1) return;

    final target = current.sessions[index];
    final nextSessions = List<StockCountSession>.of(current.sessions)
      ..removeAt(index);
    final nextSelection = Set<String>.of(current.selectedSessionIds)
      ..remove(event.sessionId);

    final timer = Timer(undoWindow, () {
      if (!isClosed) {
        add(StockSessionDeleteCommitted(target.id));
      }
    });
    _pendingDelete = (session: target, index: index, timer: timer);

    emit(
      _updateLoaded(
        current,
        sessions: nextSessions,
        selectedSessionIds: nextSelection,
        effect: StockSessionsUndoDeleteEffect(_nextEffectId(), target.title),
      ),
    );
  }

  void _onDeleteUndone(
    StockSessionDeleteUndone event,
    Emitter<StockSessionsState> emit,
  ) {
    final pending = _pendingDelete;
    if (pending == null) return;
    _pendingDelete = null;
    pending.timer.cancel();

    final current = state;
    if (current is StockSessionsLoaded) {
      final nextSessions = List<StockCountSession>.of(current.sessions);
      final insertAt = math.min(pending.index, nextSessions.length);
      nextSessions.insert(insertAt, pending.session);
      emit(_updateLoaded(current, sessions: nextSessions));
    }
  }

  Future<void> _onDeleteCommitted(
    StockSessionDeleteCommitted event,
    Emitter<StockSessionsState> emit,
  ) async {
    final pending = _pendingDelete;
    if (pending == null || pending.session.id != event.sessionId) return;
    _pendingDelete = null;
    pending.timer.cancel();

    final result = await _deleteSession(event.sessionId);
    if (emit.isDone) return;
    if (result case Err(:final failure)) {
      final current = state;
      if (current is StockSessionsLoaded) {
        final nextSessions = List<StockCountSession>.of(current.sessions);
        final insertAt = math.min(pending.index, nextSessions.length);
        nextSessions.insert(insertAt, pending.session);
        emit(
          _updateLoaded(
            current,
            sessions: nextSessions,
            effect: StockSessionsErrorEffect(_nextEffectId(), failure.message),
          ),
        );
      }
    }
  }

  void _onSelectionToggled(
    StockSessionSelectionToggled event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is! StockSessionsLoaded) return;
    final next = Set<String>.of(current.selectedSessionIds);
    if (!next.add(event.sessionId)) {
      next.remove(event.sessionId);
    }
    emit(_updateLoaded(current, selectedSessionIds: next));
  }

  void _onSelectionCleared(
    StockSessionSelectionCleared event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is! StockSessionsLoaded || current.selectedSessionIds.isEmpty) {
      return;
    }
    emit(_updateLoaded(current, selectedSessionIds: const {}));
  }

  Future<void> _onMerged(
    StockSessionsMerged event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is! StockSessionsLoaded) return;

    final sessionIds = current.selectedSessionIds.toList(growable: false);
    final started = StockOperationTaskManager.instance.startMerge(
      useCase: _mergeSessions,
      sessionIds: sessionIds,
      title: event.title,
      warehouseName: event.warehouseName,
    );

    void onManagerTick() {
      if (emit.isDone) return;
      final task = StockOperationTaskManager.instance.mergeTaskFor(
        started.taskKey,
      );
      final s = state;
      if (task != null && task.isRunning && s is StockSessionsLoaded) {
        emit(s.copyWith(mergeProgress: task.progress, effect: null));
      }
    }

    StockOperationTaskManager.instance.addListener(onManagerTick);

    emit(
      _updateLoaded(
        current,
        selectedSessionIds: const {},
        isMerging: true,
        mergeProgress: const StockOperationProgress(
          phase: StockOperationPhase.reading,
        ),
      ),
    );

    try {
      final result = await started.future;
      if (emit.isDone) return;

      final latest = state;
      if (latest is! StockSessionsLoaded) return;

      switch (result) {
        case Ok(:final value):
          emit(
            _updateLoaded(
              latest,
              sessions: [value.mergedSession, ...latest.sessions],
              selectedSessionIds: const {},
              isMerging: false,
              effect: StockSessionsMergedEffect(_nextEffectId(), value),
            ),
          );
        case Err(:final failure):
          emit(
            _updateLoaded(
              latest,
              isMerging: false,
              effect: StockSessionsErrorEffect(
                _nextEffectId(),
                failure.message,
              ),
            ),
          );
      }
    } finally {
      StockOperationTaskManager.instance.removeListener(onManagerTick);
    }
  }

  Future<void> _onSync(
    StockSessionsSyncRequested event,
    Emitter<StockSessionsState> emit,
  ) async {
    _isManualSyncInProgress = true;
    final current = state;
    if (current is StockSessionsLoaded) {
      emit(_updateLoaded(current, syncStatus: SyncStatus.syncing));
    }
    try {
      await _syncController.sync();
      if (emit.isDone) return;
      final result = await _listSessions();
      if (emit.isDone) return;
      switch (result) {
        case Ok(:final value):
          final visible = _filterPendingDelete(value);
          final latest = state;
          if (latest is StockSessionsLoaded) {
            emit(
              _updateLoaded(
                latest,
                sessions: visible,
                selectedSessionIds: _pruneSelection(
                  latest.selectedSessionIds,
                  visible,
                ),
                syncStatus: SyncStatus.idle,
              ),
            );
          } else {
            emit(
              _buildLoaded(
                sessions: visible,
                syncStatus: SyncStatus.idle,
              ),
            );
          }
        case Err(:final failure):
          final latest = state;
          if (latest is StockSessionsLoaded) {
            emit(
              _updateLoaded(
                latest,
                syncStatus: SyncStatus.error,
                effect: StockSessionsErrorEffect(
                  _nextEffectId(),
                  failure.message,
                ),
              ),
            );
          }
      }
    } on Object catch (e) {
      if (emit.isDone) return;
      final latest = state;
      if (latest is StockSessionsLoaded) {
        emit(
          _updateLoaded(
            latest,
            syncStatus: SyncStatus.error,
            effect: StockSessionsErrorEffect(_nextEffectId(), e.toString()),
          ),
        );
      }
    } finally {
      _isManualSyncInProgress = false;
    }
  }

  void _onSyncStatusUpdated(
    StockSessionsSyncStatusUpdated event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is! StockSessionsLoaded) return;
    final wasSyncing = current.syncStatus == SyncStatus.syncing;
    if (current.syncStatus != event.status) {
      emit(_updateLoaded(current, syncStatus: event.status));
    }
    if (!_isManualSyncInProgress &&
        wasSyncing &&
        event.status == SyncStatus.idle) {
      add(const StockSessionsLoadRequested());
    }
  }

  @override
  Future<void> close() async {
    await _syncSub?.cancel();
    final pending = _pendingDelete;
    if (pending != null) {
      _pendingDelete = null;
      pending.timer.cancel();
      await _deleteSession(pending.session.id);
    }
    return super.close();
  }
}
