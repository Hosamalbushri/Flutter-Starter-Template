import 'package:core_settings/core_settings.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../domain/services/core_settings_sync_controller.dart';
import '../../locator.dart';
import '../datasources/core_settings_remote_data_source.dart';
import '../local/company_local_data_source.dart';
import '../local/package_settings_local_data_source.dart';
import 'core_settings_sync_service.dart';

/// DI module providing [CoreSettingsSyncController] with an inert local-only
/// fallback when backend sync primitives ([ConnectivitySource],
/// [SyncCursorStore]) are not registered.
@module
abstract class CoreSettingsSyncModule {
  @lazySingleton
  CoreSettingsSyncController provideCoreSettingsSyncController(
    CompanyLocalDataSource companyLocal,
    PackageSettingsLocalDataSource settingsLocal,
    PackageSettingsRepository settingsRepository,
    CoreSettingsRemoteDataSource remote,
  ) {
    if (getIt.isRegistered<ConnectivitySource>() &&
        getIt.isRegistered<SyncCursorStore>()) {
      return CoreSettingsSyncService(
        companyLocal,
        settingsLocal,
        settingsRepository,
        remote,
        getIt<ConnectivitySource>(),
        getIt<SyncCursorStore>(),
      );
    }
    settingsRepository.setSyncBridge(settingsLocal);
    return const _LocalOnlyCoreSettingsSyncController();
  }
}

final class _LocalOnlyCoreSettingsSyncController
    implements CoreSettingsSyncController {
  const _LocalOnlyCoreSettingsSyncController();

  @override
  SyncStatus get statusNow => SyncStatus.idle;

  @override
  Stream<SyncStatus> get statusStream => const Stream<SyncStatus>.empty();

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> sync() async {}
}
