import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../repositories/wallet_statements_repository.dart';

class AddManualTransactionParams {
  const AddManualTransactionParams({
    required this.accountKind,
    required this.rawNumber,
    this.displayName,
    required this.debit,
    required this.credit,
    required this.currency,
    required this.operationLabel,
    this.note,
    this.timestamp,
  });

  final AccountKind accountKind;
  final String rawNumber;
  final String? displayName;
  final double debit;
  final double credit;
  final String currency;
  final String operationLabel;
  final String? note;
  final DateTime? timestamp;
}

/// Persists a manual transaction into ObjectBox under an existing or new account.
@injectable
class AddManualTransactionUseCase
    extends UseCase<AddManualTransactionParams, void> {
  const AddManualTransactionUseCase(this._repository);

  final WalletStatementsRepository _repository;

  @override
  Future<Result<void>> call(AddManualTransactionParams param) => runGuarded(
    () => _repository.addManualTransaction(
      accountKind: param.accountKind,
      rawNumber: param.rawNumber,
      displayName: param.displayName,
      debit: param.debit,
      credit: param.credit,
      currency: param.currency,
      operationLabel: param.operationLabel,
      note: param.note,
      timestamp: param.timestamp,
    ),
  );
}
