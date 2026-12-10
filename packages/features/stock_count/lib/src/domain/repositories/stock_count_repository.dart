import '../entities/stock_count_item.dart';
import '../entities/stock_count_session.dart';

/// Domain contract for stock count sessions and items persistence.
abstract interface class StockCountRepository {
  Future<List<StockCountSession>> listSessions();

  Future<StockCountSession?> getSession(String sessionId);

  Future<StockCountSession> createSession(CreateStockSessionInput input);

  Future<void> deleteSession(String sessionId);

  Future<StockCountSession> finalizeSession(String sessionId);

  Future<List<StockCountItem>> listItems(String sessionId);

  Future<StockCountItem> upsertItem(StockCountItemInput input);

  Future<StockCountItem?> recordCountByBarcode({
    required String sessionId,
    required String barcode,
    required double delta,
  });

  Future<StockCountItem> setItemCountedBreakdown({
    required String itemId,
    required int mainQty,
    required int subQty,
    required int analyticalQty,
    String? notes,
  });

  Future<int> applyBatchCounts({
    required String sessionId,
    required Map<String, double> barcodeDeltas,
  });

  Future<int> importItems({
    required String sessionId,
    required List<StockCountItemInput> items,
  });
}
