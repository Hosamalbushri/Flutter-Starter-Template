import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../repositories/collections_repository.dart';

@injectable
class DeleteCollectionUseCase extends UseCase<String, void> {
  const DeleteCollectionUseCase(this._repository, [this._entitlements]);

  final CollectionsRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<void>> call(String param) async {
    final result = await runResultGuarded(() => _repository.delete(param));
    if (result case Ok<void>()) {
      _entitlements?.adjustLocalUsage(QuotaKey.collections, -1);
    }
    return result;
  }
}
