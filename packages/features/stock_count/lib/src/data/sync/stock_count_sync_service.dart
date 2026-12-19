import 'package:database/database.dart';
import 'package:injectable/injectable.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../domain/services/stock_count_sync_controller.dart';
import '../datasources/stock_count_remote_data_source.dart';
import '../local/stock_count_local_data_source.dart';
import 'stock_count_sync_adapter.dart';

@LazySingleton(as: StockCountSyncController)
class StockCountSyncService implements StockCountSyncController {
  StockCountSyncService(
    StockCountLocalDataSource local,
    StockCountRemoteDataSource remote,
    ConnectivitySource connectivity,
    SyncCursorStore cursors,
  ) : _scheduler = SyncScheduler(
        OfflineCrudSync<StockCountSessionEntity>(
          local,
          StockCountSyncAdapter(remote),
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
