import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:storage/storage.dart';

/// Bridges ObjectBox into the injectable DI graph. `@preResolve` makes
/// `configureDependencies()` async so the native store has a chance to open
/// before any consumer is constructed.
@module
abstract class ObjectBoxModule {
  @preResolve
  @singleton
  Future<ObjectBox> provideObjectBox(AuthTokenStore tokenStore) async {
    await tokenStore.load();
    return ObjectBox.open(accountId: tokenStore.activeAccountId);
  }

  @singleton
  Store provideStore(ObjectBox objectBox) => objectBox.store;

  @singleton
  AtomicWriteCoordinator provideAtomicWriteCoordinator(Store store) =>
      ObjectBoxAtomicWriteCoordinator(store);
}
