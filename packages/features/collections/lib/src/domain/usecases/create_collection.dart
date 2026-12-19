import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../entities/collection.dart';
import '../repositories/collections_repository.dart';
import '_collection_validation.dart';

@injectable
class CreateCollectionUseCase extends UseCase<CollectionInput, Collection> {
  const CreateCollectionUseCase(this._repository, [this._entitlements]);

  final CollectionsRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<Collection>> call(CollectionInput param) async {
    final failure = validateCollectionInput(param);
    if (failure != null) return Err(failure);

    final entitlements = _entitlements;
    if (entitlements != null) {
      final guard = entitlements.guardQuota(QuotaKey.collections);
      if (guard case Err<void>(:final failure)) {
        return Err(failure);
      }
    }

    final result = await runResultGuarded(() => _repository.create(param));
    if (result case Ok<Collection>()) {
      entitlements?.adjustLocalUsage(QuotaKey.collections, 1);
    }
    return result;
  }
}
