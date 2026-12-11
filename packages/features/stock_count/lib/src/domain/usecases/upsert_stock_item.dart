import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../repositories/stock_count_repository.dart';

@injectable
class UpsertStockItemUseCase
    extends UseCase<StockCountItemInput, StockCountItem> {
  const UpsertStockItemUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountItem>> call(StockCountItemInput param) {
    if (param.sku.trim().isEmpty && param.barcode.trim().isEmpty) {
      return Future.value(
        const Err(ValidationFailure('SKU or barcode is required')),
      );
    }
    if (param.name.trim().isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Item name is required')),
      );
    }
    return runGuarded(() => _repository.upsertItem(param));
  }
}
