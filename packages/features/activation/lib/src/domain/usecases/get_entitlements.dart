import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/activation.dart';
import '../repositories/activation_repository.dart';

@injectable
class GetEntitlementsUseCase extends UseCase<String, EntitlementsSnapshot> {
  const GetEntitlementsUseCase(this._repository);

  final ActivationRepository _repository;

  @override
  Future<Result<EntitlementsSnapshot>> call(String param) =>
      runResultGuarded(() => _repository.getEntitlements(userId: param));
}
