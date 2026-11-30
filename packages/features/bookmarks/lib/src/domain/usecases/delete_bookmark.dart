import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../repositories/bookmarks_repository.dart';

@injectable
class DeleteBookmarkUseCase extends UseCase<String, void> {
  const DeleteBookmarkUseCase(this._repository, [this._entitlements]);

  final BookmarksRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<void>> call(String param) async {
    final result = await runResultGuarded(() => _repository.delete(param));
    if (result case Ok<void>()) {
      _entitlements?.adjustLocalUsage(QuotaKey.bookmarks, -1);
    }
    return result;
  }
}
