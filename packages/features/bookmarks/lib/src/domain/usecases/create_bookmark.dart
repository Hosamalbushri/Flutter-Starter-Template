import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../entities/bookmark.dart';
import '../repositories/bookmarks_repository.dart';
import '_bookmark_validation.dart';

@injectable
class CreateBookmarkUseCase extends UseCase<BookmarkInput, Bookmark> {
  const CreateBookmarkUseCase(this._repository, [this._entitlements]);

  final BookmarksRepository _repository;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<Bookmark>> call(BookmarkInput param) async {
    final failure = validateBookmarkInput(param);
    if (failure != null) return Err(failure);

    final entitlements = _entitlements;
    if (entitlements != null) {
      final guard = entitlements.guardQuota(QuotaKey.bookmarks);
      if (guard case Err<void>(:final failure)) {
        return Err(failure);
      }
    }

    final result = await runResultGuarded(() => _repository.create(param));
    if (result case Ok<Bookmark>()) {
      entitlements?.adjustLocalUsage(QuotaKey.bookmarks, 1);
    }
    return result;
  }
}
