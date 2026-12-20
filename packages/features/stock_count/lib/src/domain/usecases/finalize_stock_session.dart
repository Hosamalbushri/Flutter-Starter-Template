import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_session.dart';
import '../repositories/stock_count_repository.dart';

@injectable
class FinalizeStockSessionUseCase extends UseCase<String, StockCountSession> {
  const FinalizeStockSessionUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountSession>> call(String param) =>
      runGuarded(() => _repository.finalizeSession(param));
}
