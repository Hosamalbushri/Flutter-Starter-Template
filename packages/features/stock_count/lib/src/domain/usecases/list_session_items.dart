import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../repositories/stock_count_repository.dart';

@injectable
class ListSessionItemsUseCase extends UseCase<String, List<StockCountItem>> {
  const ListSessionItemsUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<List<StockCountItem>>> call(String param) =>
      runGuarded(() => _repository.listItems(param));
}
