import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../repositories/wallet_statements_repository.dart';

class ReassignTransactionParams {
  const ReassignTransactionParams({
    required this.deduplicationKeys,
    required this.targetKind,
    required this.targetRawNumber,
    this.targetDisplayName,
  });

  final List<String> deduplicationKeys;
  final AccountKind targetKind;
  final String targetRawNumber;
  final String? targetDisplayName;
}

/// Reassigns one or more existing transactions from their current account(s)
/// to a target account (by point/phone number) in ObjectBox.
@injectable
class ReassignTransactionUseCase
    extends UseCase<ReassignTransactionParams, void> {
  const ReassignTransactionUseCase(this._repository);

  final WalletStatementsRepository _repository;

  @override
  Future<Result<void>> call(ReassignTransactionParams param) => runGuarded(
    () => _repository.reassignTransactions(
      deduplicationKeys: param.deduplicationKeys,
      targetKind: param.targetKind,
      targetRawNumber: param.targetRawNumber,
      targetDisplayName: param.targetDisplayName,
    ),
  );
}
