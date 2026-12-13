import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../domain/services/core_settings_sync_controller.dart';
import '../datasources/core_settings_remote_data_source.dart';
import '../local/company_local_data_source.dart';
import 'core_settings_sync_adapter.dart';

/// Offline-first sync orchestrator for `core_settings` companies.
@LazySingleton(as: CoreSettingsSyncController)
class CoreSettingsSyncService implements CoreSettingsSyncController {
  /// Creates a [CoreSettingsSyncService].
  CoreSettingsSyncService(
    CompanyLocalDataSource local,
    CoreSettingsRemoteDataSource remote,
    ConnectivitySource connectivity,
    SyncCursorStore cursors,
  ) : _scheduler = SyncScheduler(
        OfflineCrudSync<CompanyEntity>(
          local,
          CompanySyncAdapter(remote),
          cursors,
        ).run,
        connectivity,
      );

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
