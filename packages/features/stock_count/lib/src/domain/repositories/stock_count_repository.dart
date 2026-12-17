import '../entities/stock_count_item.dart';
import '../entities/stock_count_session.dart';
import '../entities/stock_quantity_breakdown.dart';

/// Domain contract for stock count sessions and items persistence.
abstract interface class StockCountRepository {
  Future<List<StockCountSession>> listSessions();

  Future<StockCountSession?> getSession(String sessionId);

  Future<StockCountSession> createSession(CreateStockSessionInput input);

  Future<StockCountSession> setSessionBlindMode({
    required String sessionId,
    required bool isBlindCount,
    String? lockPinHash,
  });

  Future<void> deleteSession(String sessionId);

  Future<StockCountSession> finalizeSession(String sessionId);

  Future<List<StockCountItem>> listItems(String sessionId);

  Future<StockItemsPage> listItemsPage({
    required String sessionId,
    String query = '',
    StockSearchScope searchScope = StockSearchScope.all,
    StockItemsFilter filter = StockItemsFilter.all,
    bool positiveExpectedOnly = false,
    bool includeTotalCount = true,
    StockItemsSort sort = StockItemsSort.nameAsc,
    int offset = 0,
    int limit = 30,
  });

  Future<StockCountItem?> findFirstUncountedItem(String sessionId);

  Future<StockCountItem> upsertItem(StockCountItemInput input);

  Future<StockCountItem?> recordCountByBarcode({
    required String sessionId,
    required String barcode,
    required double delta,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  });

  Future<StockCountItem> setItemCountedBreakdown({
    required String itemId,
    required int mainQty,
    required int subQty,
    required int analyticalQty,
    String? notes,
    bool markUncounted = false,
  });

  Future<StockCountItem> linkBarcodeToItem({
    required String itemId,
    required String barcode,
  });

  Future<int> applyBatchCounts({
    required String sessionId,
    required Map<String, double> barcodeDeltas,
    StockCountUnitLevel unit = StockCountUnitLevel.main,
  });

  Future<int> importItems({
    required String sessionId,
    required List<StockCountItemInput> items,
  });
}
