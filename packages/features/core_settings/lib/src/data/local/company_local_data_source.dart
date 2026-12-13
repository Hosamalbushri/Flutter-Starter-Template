import 'package:database/database.dart';
import 'package:injectable/injectable.dart' hide Order;
import 'package:rev_sync/rev_sync.dart';

/// ObjectBox-backed local store for companies, implementing `SyncLocalStore`.
abstract interface class CompanyLocalDataSource
    implements SyncLocalStore<CompanyEntity> {
  /// Returns all non-deleted companies ordered by creation date descending.
  Future<List<CompanyEntity>> listVisibleCompanies();

  /// Persists or updates a [CompanyEntity] and returns it.
  Future<CompanyEntity> putCompany(CompanyEntity entity);
}

/// ObjectBox implementation of [CompanyLocalDataSource].
@LazySingleton(as: CompanyLocalDataSource)
class ObjectBoxCompanyDataSource implements CompanyLocalDataSource {
  /// Creates an [ObjectBoxCompanyDataSource].
  ObjectBoxCompanyDataSource(Store store)
    : _box = store.box<CompanyEntity>();

  final Box<CompanyEntity> _box;

  @override
  Future<List<CompanyEntity>> listVisibleCompanies() async {
    final query = _box
        .query(
          CompanyEntity_.syncStateCode.notEquals(
            SyncState.pendingDelete.code,
          ),
        )
        .order(CompanyEntity_.createdAt, flags: Order.descending)
        .build();
    try {
      return query.find();
    } finally {
      query.close();
    }
  }

  @override
  Future<CompanyEntity> putCompany(CompanyEntity entity) async {
    await put(entity);
    return entity;
  }

  @override
  Future<CompanyEntity?> getByUuid(String uuid) async {
    final query = _box.query(CompanyEntity_.uuid.equals(uuid)).build();
    try {
      return query.findFirst();
    } finally {
      query.close();
    }
  }

  @override
  Future<List<CompanyEntity>> listPending() async {
    final pendingCodes = <int>[
      SyncState.pendingCreate.code,
      SyncState.pendingUpdate.code,
      SyncState.pendingDelete.code,
    ];
    final query = _box
        .query(CompanyEntity_.syncStateCode.oneOf(pendingCodes))
        .order(CompanyEntity_.updatedAt)
        .build();
    try {
      return query.find();
    } finally {
      query.close();
    }
  }

  @override
  Future<void> put(CompanyEntity row) async {
    final existing = await getByUuid(row.uuid);
    if (existing != null && row.id == 0) {
      row.id = existing.id;
    }
    _box.put(row);
  }

  @override
  Future<void> hardDelete(CompanyEntity row) async {
    if (row.id != 0) {
      _box.remove(row.id);
      return;
    }
    final existing = await getByUuid(row.uuid);
    if (existing != null) {
      _box.remove(existing.id);
    }
  }
}
