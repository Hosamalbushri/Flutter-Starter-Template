import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../repositories/wallet_statements_repository.dart';

class ListWalletStatementsParams {
  const ListWalletStatementsParams({
    this.kind,
    this.currency,
    this.query,
    this.searchScope = WalletSearchScope.all,
    this.sort = WalletAccountsSort.highestVolumeDesc,
    this.offset = 0,
    this.limit = 30,
    this.perspective = StatementPerspective.wallet,
  });

  final AccountKind? kind;
  final String? currency;
  final String? query;
  final WalletSearchScope searchScope;
  final WalletAccountsSort sort;
  final int offset;
  final int limit;
  final StatementPerspective perspective;
}

/// Loads persisted wallet accounts and their statements from ObjectBox
/// with search, filtering, sorting, and pagination.
@injectable
class ListWalletStatementsUseCase
    extends UseCase<ListWalletStatementsParams, WalletLedgerSnapshot> {
  const ListWalletStatementsUseCase(this._repository);

  final WalletStatementsRepository _repository;

  @override
  Future<Result<WalletLedgerSnapshot>> call(ListWalletStatementsParams param) =>
      runGuarded(
        () => _repository.loadSnapshot(
          kind: param.kind,
          currency: param.currency,
          query: param.query,
          searchScope: param.searchScope,
          sort: param.sort,
          offset: param.offset,
          limit: param.limit,
          perspective: param.perspective,
        ),
      );
}
