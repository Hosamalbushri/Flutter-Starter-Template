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

/// Parameters for paginated, database-filtered session items queries.
class ListSessionItemsPageParams {
  const ListSessionItemsPageParams({
    required this.sessionId,
    this.query = '',
    this.searchScope = StockSearchScope.all,
    this.filter = StockItemsFilter.all,
    this.positiveExpectedOnly = false,
    this.includeTotalCount = true,
    this.sort = StockItemsSort.nameAsc,
    this.offset = 0,
    this.limit = 30,
  });

  final String sessionId;
  final String query;
  final StockSearchScope searchScope;
  final StockItemsFilter filter;
  final bool positiveExpectedOnly;
  final bool includeTotalCount;
  final StockItemsSort sort;
  final int offset;
  final int limit;
}

@injectable
class ListSessionItemsPageUseCase
    extends UseCase<ListSessionItemsPageParams, StockItemsPage> {
  const ListSessionItemsPageUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockItemsPage>> call(ListSessionItemsPageParams param) =>
      runGuarded(
        () => _repository.listItemsPage(
          sessionId: param.sessionId,
          query: param.query,
          searchScope: param.searchScope,
          filter: param.filter,
          positiveExpectedOnly: param.positiveExpectedOnly,
          includeTotalCount: param.includeTotalCount,
          sort: param.sort,
          offset: param.offset,
          limit: param.limit,
        ),
      );
}
