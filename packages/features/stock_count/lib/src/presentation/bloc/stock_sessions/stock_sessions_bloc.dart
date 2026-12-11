import 'dart:async';
import 'dart:math' as math;

import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/services/stock_count_sync_controller.dart';
import '../../../domain/usecases/create_stock_session.dart';
import '../../../domain/usecases/delete_stock_session.dart';
import '../../../domain/usecases/list_stock_sessions.dart';
import '../../../domain/usecases/merge_stock_sessions.dart';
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
    on<StockSessionsSearchChanged>(_onSearchChanged);
    on<StockSessionsFilterChanged>(_onFilterChanged);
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
  ({StockCountSession session, int index, Timer timer})? _pendingDelete;

  int _nextEffectId() => ++_effectSeq;

  List<StockCountSession> _filterPendingDelete(
    List<StockCountSession> sessions,
  ) {
    final pendingId = _pendingDelete?.session.id;
    if (pendingId == null) return sessions;
    return sessions
        .where((s) => s.id != pendingId)
        .toList(growable: false);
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
    final prev = state;
    if (prev is! StockSessionsLoaded) {
      emit(const StockSessionsState.loading());
    }
    final result = await _listSessions();
    if (emit.isDone) return;
    switch (result) {
      case Ok(:final value):
        final visible = _filterPendingDelete(value);
        if (prev is StockSessionsLoaded) {
          emit(
            prev.copyWith(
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
            StockSessionsState.loaded(
              sessions: visible,
              syncStatus: _syncController.statusNow,
            ),
          );
        }
      case Err(:final failure):
        if (prev is StockSessionsLoaded) {
          emit(
            prev.copyWith(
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

  void _onSearchChanged(
    StockSessionsSearchChanged event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is StockSessionsLoaded) {
      emit(current.copyWith(searchQuery: event.query));
    }
  }

  void _onFilterChanged(
    StockSessionsFilterChanged event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is StockSessionsLoaded) {
      emit(current.copyWith(filter: event.filter));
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
    switch (result) {
      case Ok(:final value):
        final current = state;
        if (current is StockSessionsLoaded) {
          emit(
            current.copyWith(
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
            current.copyWith(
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
      current.copyWith(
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
      emit(current.copyWith(sessions: nextSessions));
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
    if (result case Err(:final failure)) {
      final current = state;
      if (current is StockSessionsLoaded) {
        final nextSessions = List<StockCountSession>.of(current.sessions);
        final insertAt = math.min(pending.index, nextSessions.length);
        nextSessions.insert(insertAt, pending.session);
        emit(
          current.copyWith(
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
    emit(current.copyWith(selectedSessionIds: next));
  }

  void _onSelectionCleared(
    StockSessionSelectionCleared event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is! StockSessionsLoaded || current.selectedSessionIds.isEmpty) {
      return;
    }
    emit(current.copyWith(selectedSessionIds: const {}));
  }

  Future<void> _onMerged(
    StockSessionsMerged event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is! StockSessionsLoaded) return;

    final result = await _mergeSessions(
      MergeStockSessionsParams(
        sessionIds: current.selectedSessionIds.toList(growable: false),
        title: event.title,
        warehouseName: event.warehouseName,
      ),
    );

    final latest = state;
    if (latest is! StockSessionsLoaded) return;

    switch (result) {
      case Ok(:final value):
        emit(
          latest.copyWith(
            sessions: [value.mergedSession, ...latest.sessions],
            selectedSessionIds: const {},
            effect: StockSessionsMergedEffect(_nextEffectId(), value),
          ),
        );
      case Err(:final failure):
        emit(
          latest.copyWith(
            effect: StockSessionsErrorEffect(_nextEffectId(), failure.message),
          ),
        );
    }
  }

  Future<void> _onSync(
    StockSessionsSyncRequested event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is StockSessionsLoaded) {
      emit(current.copyWith(syncStatus: SyncStatus.syncing));
    }
    try {
      await _syncController.sync();
      final result = await _listSessions();
      switch (result) {
        case Ok(:final value):
          final visible = _filterPendingDelete(value);
          final latest = state;
          if (latest is StockSessionsLoaded) {
            emit(
              latest.copyWith(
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
              StockSessionsState.loaded(
                sessions: visible,
                syncStatus: SyncStatus.idle,
              ),
            );
          }
        case Err(:final failure):
          final latest = state;
          if (latest is StockSessionsLoaded) {
            emit(
              latest.copyWith(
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
      final latest = state;
      if (latest is StockSessionsLoaded) {
        emit(
          latest.copyWith(
            syncStatus: SyncStatus.error,
            effect: StockSessionsErrorEffect(_nextEffectId(), e.toString()),
          ),
        );
      }
    }
  }

  void _onSyncStatusUpdated(
    StockSessionsSyncStatusUpdated event,
    Emitter<StockSessionsState> emit,
  ) {
    final current = state;
    if (current is! StockSessionsLoaded) return;
    final wasSyncing = current.syncStatus == SyncStatus.syncing;
    emit(current.copyWith(syncStatus: event.status));
    if (wasSyncing && event.status == SyncStatus.idle) {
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
