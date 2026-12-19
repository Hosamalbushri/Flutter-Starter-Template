import 'package:core_settings/core_settings.dart';
import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../domain/services/core_settings_sync_controller.dart';
import '../datasources/core_settings_remote_data_source.dart';
import '../local/company_local_data_source.dart';
import '../local/package_settings_local_data_source.dart';
import 'core_settings_sync_adapter.dart';
import 'package_settings_sync_adapter.dart';

/// Offline-first sync orchestrator for `core_settings` companies and
/// per-package settings.
@LazySingleton(as: CoreSettingsSyncController)
class CoreSettingsSyncService implements CoreSettingsSyncController {
  /// Creates a [CoreSettingsSyncService] and attaches the ObjectBox sync
  /// bridge to [PackageSettingsRepository].
  CoreSettingsSyncService(
    CompanyLocalDataSource companyLocal,
    PackageSettingsLocalDataSource settingsLocal,
    PackageSettingsRepository settingsRepository,
    CoreSettingsRemoteDataSource remote,
    ConnectivitySource connectivity,
    SyncCursorStore cursors,
  ) : _scheduler = SyncScheduler(
        () async {
          final companiesOutcome = await OfflineCrudSync<CompanyEntity>(
            companyLocal,
            CompanySyncAdapter(remote),
            cursors,
          ).run();
          final settingsOutcome = await OfflineCrudSync<PackageSettingsEntity>(
            settingsLocal,
            PackageSettingsSyncAdapter(remote),
            cursors,
          ).run();
          if (companiesOutcome == SyncOutcome.error ||
              settingsOutcome == SyncOutcome.error) {
            return SyncOutcome.error;
          }
          if (companiesOutcome == SyncOutcome.hadFailures ||
              settingsOutcome == SyncOutcome.hadFailures) {
            return SyncOutcome.hadFailures;
          }
          return SyncOutcome.ok;
        },
        connectivity,
      ) {
    settingsRepository.setSyncBridge(settingsLocal);
  }

  final SyncScheduler _scheduler;

  @override
  Stream<SyncStatus> get statusStream => _scheduler.statusStream;

  @override
  SyncStatus get statusNow => _scheduler.statusNow;

  @override
  Future<void> start() => _scheduler.start();

  @override
  Future<void> stop() => _scheduler.stop();

  @override
  Future<void> sync() => _scheduler.sync();
}
