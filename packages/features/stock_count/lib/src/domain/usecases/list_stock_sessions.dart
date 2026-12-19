import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_session.dart';
import '../repositories/stock_count_repository.dart';

@injectable
class ListStockSessionsUseCase extends NoParamUseCase<List<StockCountSession>> {
  const ListStockSessionsUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<List<StockCountSession>>> call([NoParams param = noParams]) =>
      runGuarded(_repository.listSessions);
}
