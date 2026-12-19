import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_count_session.dart';
import '../../../domain/entities/stock_quantity_breakdown.dart';
import 'stock_count_detail_event.dart';

part 'stock_count_detail_state.freezed.dart';

@immutable
class StockCountUndoSnapshot {
  const StockCountUndoSnapshot({
    required this.previousItem,
    required this.itemName,
  });

  final StockCountItem previousItem;
  final String itemName;
}

sealed class StockCountDetailEffect {
  const StockCountDetailEffect(this.id);

  final int id;
}

final class StockCountUnknownBarcodeEffect extends StockCountDetailEffect {
  const StockCountUnknownBarcodeEffect(super.id, this.barcode);

  final String barcode;
}

final class StockCountOpenItemDetailsEffect extends StockCountDetailEffect {
  const StockCountOpenItemDetailsEffect(super.id, this.item);

  final StockCountItem item;
}

final class StockCountBatchAppliedEffect extends StockCountDetailEffect {
  const StockCountBatchAppliedEffect(super.id, this.count);

  final int count;
}

final class StockCountBarcodeLinkedEffect extends StockCountDetailEffect {
  const StockCountBarcodeLinkedEffect(super.id, this.itemName);

  final String itemName;
}

final class StockCountFinalizedEffect extends StockCountDetailEffect {
  const StockCountFinalizedEffect(super.id);
}

final class StockCountUndoAvailableEffect extends StockCountDetailEffect {
  const StockCountUndoAvailableEffect(super.id, this.itemName);

  final String itemName;
}

final class StockCountExportReadyEffect extends StockCountDetailEffect {
  const StockCountExportReadyEffect(
    super.id,
    this.session,
    this.items, {
    this.filter = StockCountFilter.all,
  });

  final StockCountSession session;
  final List<StockCountItem> items;
  final StockCountFilter filter;
}

final class StockCountDetailErrorEffect extends StockCountDetailEffect {
  const StockCountDetailErrorEffect(super.id, this.message);

  final String message;
}

@freezed
sealed class StockCountDetailState with _$StockCountDetailState {
  const factory StockCountDetailState.initial() = StockCountDetailInitial;
  const factory StockCountDetailState.loading() = StockCountDetailLoading;
  const factory StockCountDetailState.loaded({
    required StockCountSession session,
    required List<StockCountItem> items,
    @Default('') String searchQuery,
    @Default(StockCountFilter.all) StockCountFilter filter,
    @Default(StockItemsSort.nameAsc) StockItemsSort sort,
    @Default(StockCountUnitLevel.main) StockCountUnitLevel activeUnit,
    @Default(false) bool inlineScannerOpen,
    @Default(false) bool hasMore,
    @Default(false) bool isLoadingMore,
    @Default(false) bool isQuerying,
    @Default(false) bool isProcessingAction,
    @Default(0) int totalMatching,
    String? lastScannedItemId,
    StockCountItem? spotlightItem,
    @Default(<String>{}) Set<String> pendingItemIds,
    @Default(false) bool isFinalizing,
    StockCountUndoSnapshot? lastUndo,
    StockCountDetailEffect? effect,
  }) = StockCountDetailLoaded;
  const factory StockCountDetailState.failure(String message) =
      StockCountDetailFailure;
}
