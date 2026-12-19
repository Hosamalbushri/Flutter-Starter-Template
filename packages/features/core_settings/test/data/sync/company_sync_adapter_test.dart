import 'package:core_settings/core_settings.dart';
import 'package:database/database.dart';
import 'package:feature_core_settings/src/data/datasources/core_settings_remote_data_source.dart';
import 'package:feature_core_settings/src/data/local/company_entity_mapper.dart';
import 'package:feature_core_settings/src/data/models/company_dto.dart';
import 'package:feature_core_settings/src/data/models/company_request.dart';
import 'package:feature_core_settings/src/data/sync/core_settings_sync_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network/network.dart';
import 'package:rev_sync/rev_sync.dart';
import 'package:test_utils/test_utils.dart';

class _MockRemoteDataSource extends Mock
    implements CoreSettingsRemoteDataSource {}

void main() {
  setUpAll(() {
    registerFallbackValue(const CompanyRequest(name: 'fallback'));
  });

  group('CompanyEntityMapper', () {
    test('round-trips Company <-> CompanyEntity with currencies', () {
      final now = DateTime.utc(2026, 12, 13);
      final company = Company(
        id: 'comp-1',
        name: 'NexaBiz',
        code: 'NBZ',
        currencies: const <Currency>[
          Currency(
            id: 'cur-1',
            code: 'SAR',
            name: 'Saudi Riyal',
            symbol: 'ر.س',
            isDefault: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final entity = CompanyEntityMapper.toEntity(
        company,
        isActive: true,
        syncStateCode: SyncState.pendingCreate.code,
        rev: 3,
      );
      expect(entity.isActive, isTrue);
      expect(entity.rev, 3);
      expect(entity.syncState, SyncState.pendingCreate);

      final restored = CompanyEntityMapper.toDomain(entity);
      expect(restored, company);
    });
  });

  group('CompanySyncAdapter', () {
    late _MockRemoteDataSource remote;
    late CompanySyncAdapter adapter;

    setUp(() {
      remote = _MockRemoteDataSource();
      adapter = CompanySyncAdapter(remote);
    });

    test('pushes create and maps response to PushApplied', () async {
      final now = DateTime.utc(2026, 12, 13);
      final entity = CompanyEntity(
        uuid: 'comp-1',
        name: 'NexaBiz',
        code: 'NBZ',
        createdAt: now,
        updatedAt: now,
      );

      when(() => remote.create(any())).thenAnswer(
        (_) async => CompanyDto(
          id: 'comp-1',
          name: 'NexaBiz',
          code: 'NBZ',
          updatedAt: now,
          rev: 1,
        ),
      );

      final result = await adapter.create(entity);
      expect(result, isA<PushApplied<CompanyEntity>>());
      final applied = result as PushApplied<CompanyEntity>;
      expect(applied.record.rev, 1);
      expect(applied.record.uuid, 'comp-1');
    });

    test('returns PushConflict on 409 during update', () async {
      final now = DateTime.utc(2026, 12, 13);
      final entity = CompanyEntity(
        uuid: 'comp-1',
        name: 'NexaBiz',
        createdAt: now,
        updatedAt: now,
        rev: 2,
      );

      when(() => remote.update(any(), any(), any())).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/api/companies/comp-1'),
          response: Response<void>(
            requestOptions: RequestOptions(path: '/api/companies/comp-1'),
            statusCode: 409,
          ),
          type: DioExceptionType.badResponse,
        ),
      );

      final result = await adapter.update(entity);
      expect(result, isA<PushConflict<CompanyEntity>>());
    });
  });
}
