import 'package:rev_sync/rev_sync.dart';

/// Lifecycle and status contract for background stock-count sync.
abstract interface class StockCountSyncController {
  Stream<SyncStatus> get statusStream;
  SyncStatus get statusNow;
  Future<void> start();
  Future<void> stop();
  Future<void> sync();
}
