import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../repositories/stock_count_repository.dart';

@injectable
class DeleteStockSessionUseCase extends UseCase<String, void> {
  const DeleteStockSessionUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<void>> call(String param) =>
      runGuarded(() => _repository.deleteSession(param));
}
