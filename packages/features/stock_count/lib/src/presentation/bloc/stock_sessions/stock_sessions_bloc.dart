import 'package:architecture/architecture.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/services/stock_count_sync_controller.dart';
import '../../../domain/usecases/create_stock_session.dart';
import '../../../domain/usecases/delete_stock_session.dart';
import '../../../domain/usecases/list_stock_sessions.dart';
import 'stock_sessions_event.dart';
import 'stock_sessions_state.dart';

@injectable
class StockSessionsBloc extends Bloc<StockSessionsEvent, StockSessionsState> {
  StockSessionsBloc(
    this._listSessions,
    this._createSession,
    this._deleteSession,
    this._syncController,
  ) : super(const StockSessionsState.initial()) {
    on<StockSessionsLoadRequested>(_onLoad);
    on<StockSessionCreated>(_onCreate);
    on<StockSessionDeleted>(_onDelete);
    on<StockSessionsSyncRequested>(_onSync);
  }

  final ListStockSessionsUseCase _listSessions;
  final CreateStockSessionUseCase _createSession;
  final DeleteStockSessionUseCase _deleteSession;
  final StockCountSyncController _syncController;

  Future<void> _onLoad(
    StockSessionsLoadRequested event,
    Emitter<StockSessionsState> emit,
  ) async {
    if (state is! StockSessionsLoaded) {
      emit(const StockSessionsState.loading());
    }
    final result = await _listSessions();
    switch (result) {
      case Ok(:final value):
        emit(StockSessionsState.loaded(sessions: value));
      case Err(:final failure):
        emit(StockSessionsState.failure(failure.message));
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
      case Ok():
        add(const StockSessionsLoadRequested());
      case Err(:final failure):
        final current = state;
        if (current is StockSessionsLoaded) {
          emit(current.copyWith(errorMessage: failure.message));
        } else {
          emit(StockSessionsState.failure(failure.message));
        }
    }
  }

  Future<void> _onDelete(
    StockSessionDeleted event,
    Emitter<StockSessionsState> emit,
  ) async {
    await _deleteSession(event.sessionId);
    add(const StockSessionsLoadRequested());
  }

  Future<void> _onSync(
    StockSessionsSyncRequested event,
    Emitter<StockSessionsState> emit,
  ) async {
    final current = state;
    if (current is StockSessionsLoaded) {
      emit(current.copyWith(isSyncing: true, errorMessage: null));
    }
    try {
      await _syncController.sync();
    } on Object catch (e) {
      if (state is StockSessionsLoaded) {
        emit(
          (state as StockSessionsLoaded).copyWith(
            isSyncing: false,
            errorMessage: e.toString(),
          ),
        );
      }
    }
    add(const StockSessionsLoadRequested());
  }
}
