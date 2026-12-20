import 'package:rev_sync/rev_sync.dart';

/// Feature-owned sync lifecycle interface for `core_settings`, exposed to the
/// host app's `FeatureModule` without leaking `data/` internals.
abstract interface class CoreSettingsSyncController {
  /// Stream of live sync status updates.
  Stream<SyncStatus> get statusStream;

  /// Latest known sync status.
  SyncStatus get statusNow;

  /// Starts background sync scheduling.
  Future<void> start();

  /// Stops background sync scheduling.
  Future<void> stop();

  /// Triggers an immediate sync run.
  Future<void> sync();
}
