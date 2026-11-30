import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import 'package:shared_contracts/shared_contracts.dart';
import '../repositories/auth_repository.dart';

typedef SignInParams = ({String username, String password});

@injectable
class SignInUseCase extends UseCase<SignInParams, AuthUser> {
  const SignInUseCase(this._repository, [this._entitlements]);

  final AuthRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<AuthUser>> call(SignInParams param) {
    if (param.username.isEmpty || param.password.isEmpty) {
      return Future.value(
        const Err(
          InvalidCredentialsFailure('Username and password are required.'),
        ),
      );
    }
    final normalizedUsername = param.username.trim().toLowerCase();
    final isExistingAccount = _repository.accounts.any(
      (a) => a.username.trim().toLowerCase() == normalizedUsername,
    );
    if (!isExistingAccount && _entitlements != null) {
      final guard = _entitlements.guardAddAccount(_repository.accounts.length);
      if (guard case Err(:final failure)) {
        return Future.value(Err(failure));
      }
    }
    return runResultGuarded(
      () => _repository.signIn(
        username: param.username,
        password: param.password,
      ),
    );
  }
}
