import 'package:analytics/analytics.dart';
import 'package:app_platform/app_platform.dart';
import 'package:config/config.dart';
// fst:package:core_settings:start
import 'package:core_settings/core_settings.dart';
// fst:package:core_settings:end
import 'package:database/database.dart';
// fst:document:engine:start
import 'package:document_engine/document_engine.dart';
// fst:document:engine:end
// fst:backend:start
import 'package:feature_activation/feature_activation.dart';
// fst:backend:end
// fst:auth:start
import 'package:feature_auth/feature_auth.dart';
// fst:auth:end
// fst:feature:bookmarks:start
import 'package:feature_bookmarks/feature_bookmarks.dart';
// fst:feature:bookmarks:end
// fst:feature:collections:start
import 'package:feature_collections/feature_collections.dart';
// fst:feature:collections:end
// fst:feature:core_settings:start
import 'package:feature_core_settings/feature_core_settings.dart';
// fst:feature:core_settings:end
// fst:document:center:start
import 'package:feature_document_center/feature_document_center.dart';
// fst:document:center:end
import 'package:feature_home/feature_home.dart';
// fst:feature:notifications:start
import 'package:feature_notifications/feature_notifications.dart';
// fst:feature:notifications:end
import 'package:feature_profile/feature_profile.dart';
// fst:feature:stock_count:start
import 'package:feature_stock_count/feature_stock_count.dart';
// fst:feature:stock_count:end
// fst:feature:wallet_statements:start
import 'package:feature_wallet_statements/feature_wallet_statements.dart';
// fst:feature:wallet_statements:end
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
// fst:network:start
import 'package:network/network.dart';
// fst:network:end
// fst:backend:start
import 'package:rev_sync/rev_sync.dart';
// fst:backend:end
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';
// fst:backend:start
import 'package:sync_connectivity_plus/sync_connectivity_plus.dart';
// fst:backend:end
import 'package:theme/theme.dart';

// fst:backend:start
import '../../core/data/sync/objectbox_sync_cursor_store.dart';
// fst:backend:end
import '../firebase.dart';
import 'injection.config.dart';
import 'reader_fallbacks.dart';

final GetIt getIt = GetIt.instance;
const String _accountScopeName = 'account';
String? _activeStoreAccountId;

/// Returns the account ID whose ObjectBox store is currently active in [getIt].
String? get activeStoreAccountId => _activeStoreAccountId;

/// Async because core database modules use `@preResolve` to open native
/// resources before any consumer is constructed. Must be awaited from `main`.
///
/// Ordering: `storage` provides the `AuthTokenStore` + `FlutterSecureStorage`
/// that `network` builds the authenticated `Dio` on, so it is listed before
/// `network`. `shared_contracts` registers `ActivityNotifier`, consumed by a
/// feature BLoC, so it precedes the feature modules. The authenticated `Dio` is
/// now provided by `network` (not by `feature_auth`), so no feature module
/// needs to be ordered relative to `feature_auth` for it.
@InjectableInit(
  externalPackageModulesBefore: [
    ExternalModule(AnalyticsPackageModule),
    ExternalModule(ConfigPackageModule),
    ExternalModule(StoragePackageModule),
    // fst:package:core_settings:start
    ExternalModule(CoreSettingsPackageModule),
    // fst:package:core_settings:end
    // fst:network:start
    ExternalModule(NetworkPackageModule),
    // fst:network:end
    ExternalModule(AppPlatformPackageModule),
    ExternalModule(ThemePackageModule),
    // fst:backend:start
    ExternalModule(SyncConnectivityPlusPackageModule),
    // fst:backend:end
    ExternalModule(SharedContractsPackageModule),
    // fst:auth:start
    ExternalModule(FeatureAuthPackageModule),
    // fst:auth:end
    // fst:feature:notifications:start
    ExternalModule(FeatureNotificationsPackageModule),
    // fst:feature:notifications:end
    // fst:feature:collections:start
    ExternalModule(FeatureCollectionsPackageModule),
    // fst:feature:collections:end
    // fst:feature:bookmarks:start
    ExternalModule(FeatureBookmarksPackageModule),
    // fst:feature:bookmarks:end
    ExternalModule(FeatureHomePackageModule),
    ExternalModule(FeatureProfilePackageModule),
    // fst:document:center:start
    ExternalModule(FeatureDocumentCenterPackageModule),
    // fst:document:center:end
    // fst:backend:start
    ExternalModule(FeatureActivationPackageModule),
    // fst:backend:end
    // fst:feature:stock_count:start
    ExternalModule(FeatureStockCountPackageModule),
    // fst:feature:stock_count:end
    // fst:feature:core_settings:start
    ExternalModule(FeatureCoreSettingsPackageModule),
    // fst:feature:core_settings:end
    // fst:feature:wallet_statements:start
    ExternalModule(FeatureWalletStatementsPackageModule),
    // fst:feature:wallet_statements:end
    // fst:feature-modules — `fst add-feature` inserts new feature modules above
  ],
)
Future<void> configureDependencies() async {
  await getIt.init();
  _activeStoreAccountId = getIt.isRegistered<AuthTokenStore>()
      ? getIt<AuthTokenStore>().activeAccountId
      : null;
  // fst:package:core_settings:start
  _applyCoreSettingsAccountScope(getIt, _activeStoreAccountId);
  // fst:package:core_settings:end
  configureFirebaseRuntimeBindings(getIt);
  // Fill in Null-Object readers for any feature dropped at scaffold time, so
  // `home` keeps working when bookmarks/collections were excluded.
  registerReaderFallbacks(getIt);
  // fst:document:engine:start
  _configureDocumentEngine(getIt);
  // fst:document:engine:end
}

/// Switches the active account-scoped dependencies (ObjectBox store, sync
/// cursors, local data sources, repositories, and feature BLoCs) to
/// [accountId] without touching app-wide singletons (auth, network, theme).
Future<void> switchAccountScope(String? accountId) async {
  if (_activeStoreAccountId == accountId) return;

  if (getIt.currentScopeName == _accountScopeName) {
    await getIt.popScope();
  }

  getIt.pushNewScope(scopeName: _accountScopeName);
  final gh = GetItHelper(getIt);
  final objectBox = await ObjectBox.open(accountId: accountId);
  getIt
    ..registerSingleton<ObjectBox>(objectBox, dispose: (ob) => ob.close())
    ..registerSingleton<Store>(objectBox.store)
    // fst:backend:start
    ..registerLazySingleton<SyncCursorStore>(
      () => ObjectBoxSyncCursorStore(getIt<Store>()),
    )
    // fst:backend:end
    ..registerSingleton<AtomicWriteCoordinator>(
      ObjectBoxAtomicWriteCoordinator(getIt<Store>()),
    );

  // fst:feature:notifications:start
  await FeatureNotificationsPackageModule().init(gh);
  // fst:feature:notifications:end
  // fst:feature:collections:start
  await FeatureCollectionsPackageModule().init(gh);
  // fst:feature:collections:end
  // fst:feature:bookmarks:start
  await FeatureBookmarksPackageModule().init(gh);
  // fst:feature:bookmarks:end
  await FeatureHomePackageModule().init(gh);
  await FeatureProfilePackageModule().init(gh);
  // fst:document:center:start
  await FeatureDocumentCenterPackageModule().init(gh);
  // fst:document:center:end
  // fst:backend:start
  await FeatureActivationPackageModule().init(gh);
  // fst:backend:end
  // fst:feature:stock_count:start
  await FeatureStockCountPackageModule().init(gh);
  // fst:feature:stock_count:end
  // fst:package:core_settings:start
  _applyCoreSettingsAccountScope(getIt, accountId);
  // fst:package:core_settings:end
  // fst:feature:core_settings:start
  await FeatureCoreSettingsPackageModule().init(gh);
  // fst:feature:core_settings:end

  registerReaderFallbacks(getIt);
  // fst:document:engine:start
  _configureDocumentEngine(getIt, forceRegister: true);
  // fst:document:engine:end
  _activeStoreAccountId = accountId;
}

// fst:package:core_settings:start
void _applyCoreSettingsAccountScope(GetIt sl, String? accountId) {
  if (sl.isRegistered<PackageSettingsRepository>()) {
    sl<PackageSettingsRepository>().setAccountScope(accountId);
  }
  if (sl.isRegistered<CompanySettingsRepository>()) {
    sl<CompanySettingsRepository>().setAccountScope(accountId);
  }
}
// fst:package:core_settings:end

/// Replaces Firebase-backed tracking adapters with inert implementations when
/// Firebase is not explicitly enabled for the current build.
void configureFirebaseRuntimeBindings(GetIt sl) {
  if (kFirebaseEnabled) return;

  if (sl.isRegistered<AnalyticsService>()) {
    sl.unregister<AnalyticsService>();
  }
  if (sl.isRegistered<CrashReporter>()) {
    sl.unregister<CrashReporter>();
  }
  // fst:network:start
  if (sl.isRegistered<PerformanceTracker>()) {
    sl.unregister<PerformanceTracker>();
  }
  // fst:network:end

  sl
    ..registerLazySingleton<AnalyticsService>(NoOpAnalyticsService.new)
    ..registerLazySingleton<CrashReporter>(NoOpCrashReporter.new);
  // fst:network:start
  sl.registerLazySingleton<PerformanceTracker>(NoOpPerformanceTracker.new);
  // fst:network:end
}

// fst:document:engine:start
void _configureDocumentEngine(GetIt sl, {bool forceRegister = false}) {
  final registry = DocumentFormatRegistry.standard();
  // fst:feature:collections:start
  if (sl.isRegistered<CollectionsImportDelegate>()) {
    registry.registerImportDelegate(sl<CollectionsImportDelegate>());
  }
  // fst:feature:collections:end
  // fst:feature:bookmarks:start
  if (sl.isRegistered<BookmarksImportDelegate>()) {
    registry.registerImportDelegate(sl<BookmarksImportDelegate>());
  }
  // fst:feature:bookmarks:end
  // fst:feature:stock_count:start
  if (sl.isRegistered<StockCountImportDelegate>()) {
    registry.registerImportDelegate(sl<StockCountImportDelegate>());
  }
  // fst:feature:stock_count:end
  if (forceRegister || !sl.isRegistered<DocumentFormatRegistry>()) {
    sl.registerSingleton<DocumentFormatRegistry>(registry);
  }
}

// fst:document:engine:end
