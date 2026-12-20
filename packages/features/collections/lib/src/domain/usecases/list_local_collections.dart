import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../entities/collection.dart';
import '../repositories/collections_repository.dart';

/// Reads collections from the local store without triggering a sync.
///
/// Used to refresh the list after a sync cycle completes, avoiding the
/// read-triggers-sync feedback loop that `ListCollectionsUseCase` would cause.
@injectable
class ListLocalCollectionsUseCase extends NoParamUseCase<List<Collection>> {
  const ListLocalCollectionsUseCase(this._repository, [this._entitlements]);

  final CollectionsRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<List<Collection>>> call([NoParams param = noParams]) async {
    final result = await runResultGuarded(_repository.listLocal);
    if (result case Ok<List<Collection>>(:final value)) {
      _entitlements?.syncLocalUsage(QuotaKey.collections, value.length);
    }
    return result;
  }
}
