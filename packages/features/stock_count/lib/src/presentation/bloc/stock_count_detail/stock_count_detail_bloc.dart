import 'package:architecture/architecture.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/repositories/stock_count_repository.dart';
import '../../../domain/usecases/finalize_stock_session.dart';
import '../../../domain/usecases/get_stock_session.dart';
import '../../../domain/usecases/list_session_items.dart';
import '../../../domain/usecases/record_item_count.dart';
import 'stock_count_detail_event.dart';
import 'stock_count_detail_state.dart';

@injectable
class StockCountDetailBloc
    extends Bloc<StockCountDetailEvent, StockCountDetailState> {
  StockCountDetailBloc(
    this._getSession,
    this._listItems,
    this._recordItemCount,
    this._setItemCountedQty,
    this._finalizeSession,
    this._repository,
  ) : super(const StockCountDetailState.initial()) {
    on<StockCountDetailLoadRequested>(_onLoad);
    on<StockCountSearchChanged>(_onSearchChanged);
    on<StockCountFilterChanged>(_onFilterChanged);
    on<StockCountBarcodeScanned>(_onBarcodeScanned);
    on<StockCountBatchScanned>(_onBatchScanned);
    on<StockCountItemQtyUpdated>(_onQtyUpdated);
    on<StockCountItemAdded>(_onItemAdded);
    on<StockCountSessionFinalized>(_onFinalized);
    on<StockCountUnknownBarcodeDismissed>(_onUnknownDismissed);
  }

  final GetStockSessionUseCase _getSession;
  final ListSessionItemsUseCase _listItems;
  final RecordItemCountUseCase _recordItemCount;
  final SetItemCountedQtyUseCase _setItemCountedQty;
  final FinalizeStockSessionUseCase _finalizeSession;
  final StockCountRepository _repository;

  String? _sessionId;

  Future<void> _onLoad(
    StockCountDetailLoadRequested event,
    Emitter<StockCountDetailState> emit,
  ) async {
    _sessionId = event.sessionId;
    if (state is! StockCountDetailLoaded) {
      emit(const StockCountDetailState.loading());
    }
    await _reload(emit);
  }

  Future<void> _reload(
    Emitter<StockCountDetailState> emit, {
    String? unknownBarcode,
    String? infoMessage,
    String? errorMessage,
  }) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    final sessionRes = await _getSession(sessionId);
    final itemsRes = await _listItems(sessionId);

    switch ((sessionRes, itemsRes)) {
      case (Ok(value: final session?), Ok(value: final items)):
        final prev = state;
        final query = prev is StockCountDetailLoaded ? prev.searchQuery : '';
        final filter = prev is StockCountDetailLoaded
            ? prev.filter
            : StockCountFilter.all;
        emit(
          StockCountDetailState.loaded(
            session: session,
            items: items,
            searchQuery: query,
            filter: filter,
            unknownBarcode: unknownBarcode,
            infoMessage: infoMessage,
            errorMessage: errorMessage,
          ),
        );
      case (Ok(value: null), _):
        emit(
          const StockCountDetailState.failure('Stock count session not found'),
        );
      case (Err(:final failure), _):
        emit(StockCountDetailState.failure(failure.message));
      case (_, Err(:final failure)):
        emit(StockCountDetailState.failure(failure.message));
    }
  }

  void _onSearchChanged(
    StockCountSearchChanged event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(
        current.copyWith(
          searchQuery: event.query,
          infoMessage: null,
          errorMessage: null,
        ),
      );
    }
  }

  void _onFilterChanged(
    StockCountFilterChanged event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(
        current.copyWith(
          filter: event.filter,
          infoMessage: null,
          errorMessage: null,
        ),
      );
    }
  }

  Future<void> _onBarcodeScanned(
    StockCountBarcodeScanned event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    final res = await _recordItemCount(
      RecordBarcodeCountParams(
        sessionId: sessionId,
        barcode: event.barcode,
        delta: event.delta,
      ),
    );
    switch (res) {
      case Ok(value: final item?):
        await _reload(emit, infoMessage: '${item.name}: ${item.countedQty}');
      case Ok(value: null):
        await _reload(emit, unknownBarcode: event.barcode);
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  Future<void> _onBatchScanned(
    StockCountBatchScanned event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null || event.items.isEmpty) return;

    final deltas = <String, double>{};
    for (final item in event.items) {
      deltas[item.rawValue] = (deltas[item.rawValue] ?? 0) + item.quantity;
    }

    final applied = await _repository.applyBatchCounts(
      sessionId: sessionId,
      barcodeDeltas: deltas,
    );
    await _reload(emit, infoMessage: 'Batch applied ($applied)');
  }

  Future<void> _onQtyUpdated(
    StockCountItemQtyUpdated event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final res = await _setItemCountedQty(
      SetItemCountParams(
        itemId: event.itemId,
        mainQty: event.mainQty,
        subQty: event.subQty,
        analyticalQty: event.analyticalQty,
        notes: event.notes,
      ),
    );
    switch (res) {
      case Ok():
        await _reload(emit);
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  Future<void> _onItemAdded(
    StockCountItemAdded event,
    Emitter<StockCountDetailState> emit,
  ) async {
    await _repository.upsertItem(event.input);
    await _reload(emit);
  }

  Future<void> _onFinalized(
    StockCountSessionFinalized event,
    Emitter<StockCountDetailState> emit,
  ) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    final res = await _finalizeSession(sessionId);
    switch (res) {
      case Ok():
        await _reload(emit);
      case Err(:final failure):
        await _reload(emit, errorMessage: failure.message);
    }
  }

  void _onUnknownDismissed(
    StockCountUnknownBarcodeDismissed event,
    Emitter<StockCountDetailState> emit,
  ) {
    final current = state;
    if (current is StockCountDetailLoaded) {
      emit(current.copyWith(unknownBarcode: null));
    }
  }
}

/// Filters [items] by [filter] and [query].
List<StockCountItem> filterStockCountItems(
  List<StockCountItem> items, {
  required StockCountFilter filter,
  required String query,
}) {
  final q = query.trim().toLowerCase();
  return items
      .where((item) {
        final matchesFilter = switch (filter) {
          StockCountFilter.all => true,
          StockCountFilter.matched =>
            item.varianceKind == StockVarianceKind.matched,
          StockCountFilter.variance =>
            item.varianceKind == StockVarianceKind.surplus ||
                item.varianceKind == StockVarianceKind.shortage,
          StockCountFilter.uncounted =>
            item.varianceKind == StockVarianceKind.uncounted,
        };
        if (!matchesFilter) return false;
        if (q.isEmpty) return true;
        return item.name.toLowerCase().contains(q) ||
            item.sku.toLowerCase().contains(q) ||
            item.barcode.toLowerCase().contains(q);
      })
      .toList(growable: false);
}
