import 'dart:convert';

import 'package:database/database.dart';
import 'package:network/network.dart';
import 'package:rev_sync/rev_sync.dart';

import '../datasources/core_settings_remote_data_source.dart';
import '../models/package_settings_dto.dart';
import '../models/package_settings_request.dart';

/// Bridges per-package settings REST endpoints to `rev_sync`.
class PackageSettingsSyncAdapter
    implements SyncRemoteAdapter<PackageSettingsEntity> {
  /// Creates a [PackageSettingsSyncAdapter].
  PackageSettingsSyncAdapter(this._remote);

  final CoreSettingsRemoteDataSource _remote;

  static const _retryable4xx = <int>{408, 429};

  @override
  String get resource => 'package_settings';

  @override
  Future<void> beforePush(PackageSettingsEntity row) async {}

  @override
  Future<PushResult<PackageSettingsEntity>> create(
    PackageSettingsEntity row,
  ) async {
    try {
      final dto = await _remote.createPackageSettings(
        _requestFor(row, includeId: true),
      );
      return PushApplied<PackageSettingsEntity>(_record(dto));
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        return const PushSuperseded<PackageSettingsEntity>();
      }
      _classify(e);
    }
  }

  @override
  Future<PushResult<PackageSettingsEntity>> update(
    PackageSettingsEntity row,
  ) async {
    try {
      final dto = await _remote.updatePackageSettings(
        row.uuid,
        _requestFor(row, includeId: false),
        _expectedRev(row),
      );
      return PushApplied<PackageSettingsEntity>(_record(dto));
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 409:
          return const PushConflict<PackageSettingsEntity>();
        case 404:
          return const PushGone<PackageSettingsEntity>();
        default:
          _classify(e);
      }
    }
  }

  @override
  Future<PushResult<PackageSettingsEntity>> delete(
    PackageSettingsEntity row,
  ) async {
    try {
      await _remote.deletePackageSettings(row.uuid, _expectedRev(row));
      return PushApplied<PackageSettingsEntity>(
        RemoteRecord<PackageSettingsEntity>(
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
          return const PushGone<PackageSettingsEntity>();
        case 409:
          return const PushConflict<PackageSettingsEntity>();
        default:
          _classify(e);
      }
    }
  }

  @override
  Future<List<RemoteRecord<PackageSettingsEntity>>> listSince(
    int cursor,
  ) async {
    try {
      final dtos = await _remote.listPackageSettings(
        since: cursor > 0 ? cursor : null,
      );
      return dtos.map(_record).toList(growable: false);
    } on DioException catch (e) {
      _classify(e);
    }
  }

  int? _expectedRev(PackageSettingsEntity row) => row.rev > 0 ? row.rev : null;

  PackageSettingsRequest _requestFor(
    PackageSettingsEntity row, {
    required bool includeId,
  }) {
    final decoded = jsonDecode(row.payloadJson) as Map<String, Object?>;
    return PackageSettingsRequest(
      id: includeId ? row.uuid : null,
      packageId: row.packageId,
      payload: decoded,
    );
  }

  RemoteRecord<PackageSettingsEntity> _record(PackageSettingsDto dto) =>
      RemoteRecord<PackageSettingsEntity>(
        uuid: dto.id,
        rev: dto.rev,
        updatedAt: dto.updatedAt,
        deleted: dto.deletedAt != null,
        build: () => PackageSettingsEntity(
          uuid: dto.id,
          packageId: dto.packageId,
          payloadJson: jsonEncode(dto.payload),
          createdAt: dto.createdAt ?? dto.updatedAt,
          updatedAt: dto.updatedAt,
          serverUpdatedAt: dto.updatedAt,
          syncStateCode: SyncState.synced.code,
          rev: dto.rev,
        ),
        apply: (entity) {
          entity.payloadJson = jsonEncode(dto.payload);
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
