import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_session.dart';
import '../repositories/stock_count_repository.dart';

@injectable
class GetStockSessionUseCase extends UseCase<String, StockCountSession?> {
  const GetStockSessionUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountSession?>> call(String param) =>
      runGuarded(() => _repository.getSession(param));
}
