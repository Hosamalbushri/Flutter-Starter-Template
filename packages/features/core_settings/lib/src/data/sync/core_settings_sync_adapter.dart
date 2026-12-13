import 'dart:convert';

import 'package:database/database.dart';
import 'package:network/network.dart';
import 'package:rev_sync/rev_sync.dart';

import '../datasources/core_settings_remote_data_source.dart';
import '../local/company_entity_mapper.dart';
import '../models/company_dto.dart';
import '../models/company_request.dart';

/// Bridges the companies REST API to `rev_sync`.
class CompanySyncAdapter implements SyncRemoteAdapter<CompanyEntity> {
  /// Creates a [CompanySyncAdapter].
  CompanySyncAdapter(this._remote);

  final CoreSettingsRemoteDataSource _remote;

  static const _retryable4xx = <int>{408, 429};

  @override
  String get resource => 'companies';

  @override
  Future<void> beforePush(CompanyEntity row) async {}

  @override
  Future<PushResult<CompanyEntity>> create(CompanyEntity row) async {
    try {
      final dto = await _remote.create(_requestFor(row, includeId: true));
      return PushApplied<CompanyEntity>(_record(dto));
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        return const PushSuperseded<CompanyEntity>();
      }
      _classify(e);
    }
  }

  @override
  Future<PushResult<CompanyEntity>> update(CompanyEntity row) async {
    try {
      final dto = await _remote.update(
        row.uuid,
        _requestFor(row, includeId: false),
        _expectedRev(row),
      );
      return PushApplied<CompanyEntity>(_record(dto));
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 409:
          return const PushConflict<CompanyEntity>();
        case 404:
          return const PushGone<CompanyEntity>();
        default:
          _classify(e);
      }
    }
  }

  @override
  Future<PushResult<CompanyEntity>> delete(CompanyEntity row) async {
    try {
      await _remote.delete(row.uuid, _expectedRev(row));
      return PushApplied<CompanyEntity>(
        RemoteRecord<CompanyEntity>(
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
          return const PushGone<CompanyEntity>();
        case 409:
          return const PushConflict<CompanyEntity>();
        default:
          _classify(e);
      }
    }
  }

  @override
  Future<List<RemoteRecord<CompanyEntity>>> listSince(int cursor) async {
    try {
      final dtos = await _remote.list(since: cursor > 0 ? cursor : null);
      return dtos.map(_record).toList(growable: false);
    } on DioException catch (e) {
      _classify(e);
    }
  }

  int? _expectedRev(CompanyEntity row) => row.rev > 0 ? row.rev : null;

  CompanyRequest _requestFor(CompanyEntity row, {required bool includeId}) {
    final decoded = jsonDecode(row.currenciesJson) as List<Object?>;
    final currencies = decoded
        .whereType<Map<String, Object?>>()
        .toList(growable: false);
    return CompanyRequest(
      id: includeId ? row.uuid : null,
      name: row.name,
      code: row.code,
      currencies: currencies,
      isActive: row.isActive,
    );
  }

  RemoteRecord<CompanyEntity> _record(CompanyDto dto) =>
      RemoteRecord<CompanyEntity>(
        uuid: dto.id,
        rev: dto.rev,
        updatedAt: dto.updatedAt,
        deleted: dto.deletedAt != null,
        build: () => CompanyEntityMapper.fromDto(
          dto,
          syncStateCode: SyncState.synced.code,
        ),
        apply: (entity) {
          entity
            ..name = dto.name
            ..code = dto.code
            ..currenciesJson = jsonEncode(dto.currencies)
            ..isActive = dto.isActive;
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
