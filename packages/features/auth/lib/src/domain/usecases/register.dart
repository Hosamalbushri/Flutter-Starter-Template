import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import 'package:shared_contracts/shared_contracts.dart';
import '../repositories/auth_repository.dart';

typedef RegisterParams = ({String username, String password});

@injectable
class RegisterUseCase extends UseCase<RegisterParams, AuthUser> {
  const RegisterUseCase(this._repository, [this._entitlements]);

  final AuthRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<AuthUser>> call(RegisterParams param) {
    if (param.username.isEmpty || param.password.isEmpty) {
      return Future.value(
        const Err(
          InvalidCredentialsFailure('Username and password are required.'),
        ),
      );
    }
    if (_entitlements != null) {
      final guard = _entitlements.guardAddAccount(_repository.accounts.length);
      if (guard case Err(:final failure)) {
        return Future.value(Err(failure));
      }
    }
    return runResultGuarded(
      () => _repository.register(
        username: param.username,
        password: param.password,
      ),
    );
  }
}
