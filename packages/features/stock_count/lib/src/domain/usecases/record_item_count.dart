import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../entities/stock_quantity_breakdown.dart';
import '../repositories/stock_count_repository.dart';

/// Parameters for recording a barcode scan or manual quantity update.
class RecordBarcodeCountParams {
  const RecordBarcodeCountParams({
    required this.sessionId,
    required this.barcode,
    this.delta = 1,
    this.unit = StockCountUnitLevel.main,
  });

  final String sessionId;
  final String barcode;
  final double delta;
  final StockCountUnitLevel unit;
}

@injectable
class RecordItemCountUseCase
    extends UseCase<RecordBarcodeCountParams, StockCountItem?> {
  const RecordItemCountUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountItem?>> call(RecordBarcodeCountParams param) {
    final code = param.barcode.trim();
    if (code.isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Barcode cannot be empty')),
      );
    }
    if (param.delta.isNaN || param.delta.isInfinite) {
      return Future.value(
        const Err(ValidationFailure('Delta must be a finite number')),
      );
    }
    return runGuarded(
      () => _repository.recordCountByBarcode(
        sessionId: param.sessionId,
        barcode: code,
        delta: param.delta,
        unit: param.unit,
      ),
    );
  }
}

/// Parameters for explicitly setting a 3-tier counted quantity on an item.
class SetItemCountParams {
  const SetItemCountParams({
    required this.itemId,
    required this.mainQty,
    this.subQty = 0,
    this.analyticalQty = 0,
    this.notes,
    this.markUncounted = false,
  });

  final String itemId;
  final int mainQty;
  final int subQty;
  final int analyticalQty;
  final String? notes;
  final bool markUncounted;
}

@injectable
class SetItemCountedQtyUseCase
    extends UseCase<SetItemCountParams, StockCountItem> {
  const SetItemCountedQtyUseCase(this._repository);

  final StockCountRepository _repository;

  static const int _maxQty = 1 << 30;

  @override
  Future<Result<StockCountItem>> call(SetItemCountParams param) {
    if (!param.markUncounted &&
        (param.mainQty < 0 || param.subQty < 0 || param.analyticalQty < 0)) {
      return Future.value(
        const Err(ValidationFailure('Counted quantities cannot be negative')),
      );
    }
    if (!param.markUncounted &&
        (param.mainQty > _maxQty ||
            param.subQty > _maxQty ||
            param.analyticalQty > _maxQty)) {
      return Future.value(
        const Err(ValidationFailure('Counted quantities exceed allowed limit')),
      );
    }
    return runGuarded(
      () => _repository.setItemCountedBreakdown(
        itemId: param.itemId,
        mainQty: param.mainQty,
        subQty: param.subQty,
        analyticalQty: param.analyticalQty,
        notes: param.notes,
        markUncounted: param.markUncounted,
      ),
    );
  }
}
