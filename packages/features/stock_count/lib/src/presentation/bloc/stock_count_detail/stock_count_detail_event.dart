import 'dart:async';

import 'package:barcode_qr/barcode_qr.dart';

import '../../../domain/entities/stock_count_item.dart';
import '../../../domain/entities/stock_quantity_breakdown.dart';

enum StockCountFilter {
  all,
  matched,
  surplus,
  shortage,
  variance,
  counted,
  uncounted,
  zeroExpected,
  negativeExpected,
}

sealed class StockCountDetailEvent {
  const StockCountDetailEvent();
}

final class StockCountDetailLoadRequested extends StockCountDetailEvent {
  const StockCountDetailLoadRequested(this.sessionId);

  final String sessionId;
}

final class StockCountSearchChanged extends StockCountDetailEvent {
  const StockCountSearchChanged(this.query);

  final String query;
}

final class StockCountSearchScopeChanged extends StockCountDetailEvent {
  const StockCountSearchScopeChanged(this.scope);

  final StockSearchScope scope;
}

final class StockCountFilterChanged extends StockCountDetailEvent {
  const StockCountFilterChanged(this.filter);

  final StockCountFilter filter;
}

final class StockCountSortChanged extends StockCountDetailEvent {
  const StockCountSortChanged(this.sort);

  final StockItemsSort sort;
}

final class StockCountFiltersReset extends StockCountDetailEvent {
  const StockCountFiltersReset();
}

final class StockCountActiveUnitChanged extends StockCountDetailEvent {
  const StockCountActiveUnitChanged(this.unit);

  final StockCountUnitLevel unit;
}

final class StockCountInlineScannerToggled extends StockCountDetailEvent {
  const StockCountInlineScannerToggled();
}

final class StockCountBarcodeScanned extends StockCountDetailEvent {
  const StockCountBarcodeScanned(
    this.barcode, {
    this.delta = 1,
    this.unit,
    this.suppressUnknownEffect = false,
    this.onComplete,
  });

  final String barcode;
  final double delta;
  final StockCountUnitLevel? unit;
  final bool suppressUnknownEffect;
  final Completer<StockCountItem?>? onComplete;
}

final class StockCountBatchScanned extends StockCountDetailEvent {
  const StockCountBatchScanned(this.items);

  final List<BarcodeBatchItem> items;
}

final class StockCountItemQtyUpdated extends StockCountDetailEvent {
  const StockCountItemQtyUpdated({
    required this.itemId,
    required this.mainQty,
    this.subQty = 0,
    this.analyticalQty = 0,
    this.notes,
  });

  final String itemId;
  final int mainQty;
  final int subQty;
  final int analyticalQty;
  final String? notes;
}

final class StockCountItemMatchedExpected extends StockCountDetailEvent {
  const StockCountItemMatchedExpected(this.itemId);

  final String itemId;
}

final class StockCountItemResetToUncounted extends StockCountDetailEvent {
  const StockCountItemResetToUncounted(this.itemId);

  final String itemId;
}

final class StockCountLastActionUndone extends StockCountDetailEvent {
  const StockCountLastActionUndone();
}

final class StockCountBarcodeLinkedToItem extends StockCountDetailEvent {
  const StockCountBarcodeLinkedToItem({
    required this.itemId,
    required this.barcode,
  });

  final String itemId;
  final String barcode;
}

final class StockCountItemAdded extends StockCountDetailEvent {
  const StockCountItemAdded(this.input);

  final StockCountItemInput input;
}

final class StockCountSessionFinalized extends StockCountDetailEvent {
  const StockCountSessionFinalized();
}

final class StockCountUnknownBarcodeDismissed extends StockCountDetailEvent {
  const StockCountUnknownBarcodeDismissed();
}

final class StockCountExportRequested extends StockCountDetailEvent {
  const StockCountExportRequested({this.filter});

  /// Optional tab filter to export. When null, exports the active tab filter.
  final StockCountFilter? filter;
}

final class StockCountNextPageRequested extends StockCountDetailEvent {
  const StockCountNextPageRequested();
}
