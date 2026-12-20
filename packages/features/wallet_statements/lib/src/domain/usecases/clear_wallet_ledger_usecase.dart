import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../repositories/wallet_statements_repository.dart';

/// Clears all persisted wallet accounts and transactions from ObjectBox.
@injectable
class ClearWalletLedgerUseCase extends NoParamUseCase<void> {
  const ClearWalletLedgerUseCase(this._repository);

  final WalletStatementsRepository _repository;

  @override
  Future<Result<void>> call([NoParams params = noParams]) =>
      runGuarded(_repository.clearAll);
}
