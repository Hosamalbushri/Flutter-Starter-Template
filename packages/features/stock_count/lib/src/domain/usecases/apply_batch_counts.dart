import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_quantity_breakdown.dart';
import '../repositories/stock_count_repository.dart';

class ApplyBatchCountsParams {
  const ApplyBatchCountsParams({
    required this.sessionId,
    required this.barcodeDeltas,
    this.unit = StockCountUnitLevel.main,
  });

  final String sessionId;
  final Map<String, double> barcodeDeltas;
  final StockCountUnitLevel unit;
}

@injectable
class ApplyBatchCountsUseCase extends UseCase<ApplyBatchCountsParams, int> {
  const ApplyBatchCountsUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<int>> call(ApplyBatchCountsParams param) {
    if (param.sessionId.trim().isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Session ID cannot be empty')),
      );
    }
    return runGuarded(
      () => _repository.applyBatchCounts(
        sessionId: param.sessionId,
        barcodeDeltas: param.barcodeDeltas,
        unit: param.unit,
      ),
    );
  }
}
