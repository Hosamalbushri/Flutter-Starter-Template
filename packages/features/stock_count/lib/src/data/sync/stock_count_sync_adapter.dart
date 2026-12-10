import 'package:database/database.dart';
import 'package:network/network.dart';
import 'package:rev_sync/rev_sync.dart';

import '../datasources/stock_count_remote_data_source.dart';
import '../models/stock_count_session_dto.dart';
import '../models/stock_count_session_request.dart';

/// Bridges the stock count REST API to `rev_sync`.
class StockCountSyncAdapter
    implements SyncRemoteAdapter<StockCountSessionEntity> {
  StockCountSyncAdapter(this._remote);

  final StockCountRemoteDataSource _remote;

  static const _retryable4xx = {401, 403, 408, 429};

  @override
  String get resource => 'stock_counts';

  @override
  Future<void> beforePush(StockCountSessionEntity row) async {}

  @override
  Future<PushResult<StockCountSessionEntity>> create(
    StockCountSessionEntity row,
  ) async {
    try {
      final dto = await _remote.create(_requestFor(row, includeId: true));
      return PushApplied(_record(dto));
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) return const PushSuperseded();
      _classify(e);
    }
  }

  @override
  Future<PushResult<StockCountSessionEntity>> update(
    StockCountSessionEntity row,
  ) async {
    try {
      final dto = await _remote.update(
        row.uuid,
        _requestFor(row, includeId: false),
        _expectedRev(row),
      );
      return PushApplied(_record(dto));
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 409:
          return const PushConflict();
        case 404:
          return const PushGone();
        default:
          _classify(e);
      }
    }
  }

  @override
  Future<PushResult<StockCountSessionEntity>> delete(
    StockCountSessionEntity row,
  ) async {
    try {
      await _remote.delete(row.uuid, _expectedRev(row));
      return PushApplied(
        RemoteRecord<StockCountSessionEntity>(
          uuid: row.uuid,
          rev: row.rev,
          updatedAt: row.updatedAt,
          deleted: true,
          build: () => row,
          apply: (_) {},
        ),
      );
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 404:
          return const PushGone();
        case 409:
          return const PushConflict();
        default:
          _classify(e);
      }
    }
  }

  @override
  Future<List<RemoteRecord<StockCountSessionEntity>>> listSince(
    int cursor,
  ) async {
    try {
      final dtos = await _remote.list(since: cursor > 0 ? cursor : null);
      return dtos.map(_record).toList(growable: false);
    } on DioException catch (e) {
      _classify(e);
    }
  }

  int? _expectedRev(StockCountSessionEntity row) =>
      row.rev > 0 ? row.rev : null;

  StockCountSessionRequest _requestFor(
    StockCountSessionEntity row, {
    required bool includeId,
  }) => StockCountSessionRequest(
    id: includeId ? row.uuid : null,
    title: row.title,
    warehouseName: row.warehouseName,
    statusCode: row.statusCode,
    completedAt: row.completedAt?.toUtc(),
  );

  RemoteRecord<StockCountSessionEntity> _record(StockCountSessionDto dto) =>
      RemoteRecord<StockCountSessionEntity>(
        uuid: dto.id,
        rev: dto.rev,
        updatedAt: dto.updatedAt,
        deleted: dto.deletedAt != null,
        build: () => StockCountSessionEntity(
          uuid: dto.id,
          title: dto.title,
          warehouseName: dto.warehouseName,
          statusCode: dto.statusCode,
          createdAt: dto.createdAt.toUtc(),
          updatedAt: dto.updatedAt.toUtc(),
          completedAt: dto.completedAt?.toUtc(),
          serverUpdatedAt: dto.updatedAt.toUtc(),
          syncStateCode: SyncState.synced.code,
          rev: dto.rev,
        ),
        apply: (entity) {
          entity
            ..title = dto.title
            ..warehouseName = dto.warehouseName
            ..statusCode = dto.statusCode
            ..completedAt = dto.completedAt?.toUtc();
        },
      );

  Never _classify(DioException e) {
    final status = e.response?.statusCode;
    if (status == null || status >= 500 || _retryable4xx.contains(status)) {
      throw SyncTransientException(e.message ?? 'Network error ($status)');
    }
    throw SyncTerminalException('HTTP $status: ${e.message}');
  }
}
