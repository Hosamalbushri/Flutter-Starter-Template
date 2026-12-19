import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../repositories/stock_count_repository.dart';

class LinkBarcodeToItemParams {
  const LinkBarcodeToItemParams({
    required this.itemId,
    required this.barcode,
  });

  final String itemId;
  final String barcode;
}

@injectable
class LinkBarcodeToItemUseCase
    extends UseCase<LinkBarcodeToItemParams, StockCountItem> {
  const LinkBarcodeToItemUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountItem>> call(LinkBarcodeToItemParams param) {
    if (param.barcode.trim().isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Barcode cannot be empty')),
      );
    }
    return runGuarded(
      () => _repository.linkBarcodeToItem(
        itemId: param.itemId,
        barcode: param.barcode.trim(),
      ),
    );
  }
}
