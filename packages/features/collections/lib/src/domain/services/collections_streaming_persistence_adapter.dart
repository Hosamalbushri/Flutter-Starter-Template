import 'package:architecture/architecture.dart';
import 'package:clock/clock.dart';
import 'package:database/database.dart';
import 'package:document_engine/document_engine.dart';
import 'package:rev_sync/rev_sync.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:uuid/uuid.dart';

import '../entities/collection.dart';
import '../repositories/collections_repository.dart';

/// Transactional persistence adapter for streaming collections import.
class CollectionsStreamingPersistenceAdapter
    implements ImportPersistenceAdapter {
  CollectionsStreamingPersistenceAdapter({
    required this.repository,
    required this.bookmarkSummaries,
    required this.atomic,
    required this.duplicatePolicy,
    this.columnMappings = const {},
    this.store,
    this.jobId,
    this.maxNewCreates,
  });

  final CollectionsRepository repository;
  final BookmarkSummariesReader bookmarkSummaries;
  final AtomicWriteCoordinator atomic;
  final DuplicatePolicy duplicatePolicy;
  final Map<String, String> columnMappings;
  final Store? store;
  final String? jobId;
  final int? maxNewCreates;

  bool _inTransaction = false;
  Map<String, Collection> _existingByName = {};
  Map<String, Collection> _existingById = {};
  Set<String> _validBookmarkIds = {};

  final List<String> _createdIds = [];
  final Map<String, Collection> _originalsById = {};
  final List<String> _updatedIds = [];
  final List<String> _skippedIds = [];
  final List<String> _errors = [];
  int _persistedCount = 0;
  int _duplicateCount = 0;
  ObjectBoxImportStaging? _durableStaging;
  Map<String, CollectionEntity> _collectionEntitiesById = {};
  bool _durableMutationOccurred = false;

  List<String> get createdIds => List.unmodifiable(_createdIds);
  List<String> get updatedIds => List.unmodifiable(_updatedIds);
  List<String> get skippedIds => List.unmodifiable(_skippedIds);
  List<String> get errors => List.unmodifiable(_errors);
  int get persistedCount => _persistedCount;
  int get duplicateCount => _duplicateCount;

  void _assertCanCreate() {
    final cap = maxNewCreates;
    if (cap != null && _createdIds.length >= cap) {
      throw DocumentPersistenceFailure(
        'Quota exceeded: at most $cap new collections can be created.',
        rolledBack: false,
      );
    }
  }

  @override
  Future<void> beginTransaction() async {
    _inTransaction = true;
    _persistedCount = 0;
    _duplicateCount = 0;
    _createdIds.clear();
    _updatedIds.clear();
    _skippedIds.clear();
    _errors.clear();
    _durableMutationOccurred = false;
    final durableStore = store;
    if (durableStore != null) {
      _durableStaging = ObjectBoxImportStaging(
        store: durableStore,
        atomic: atomic,
        jobId: jobId ?? const Uuid().v4(),
      );
      _collectionEntitiesById = {
        for (final entity in durableStore.box<CollectionEntity>().getAll())
          if (entity.syncState != SyncState.pendingDelete) entity.uuid: entity,
      };
    }

    if (repository is CollectionsImportBatchRepository) {
      (repository as CollectionsImportBatchRepository).beginImportBatch();
    }

    try {
      final existingResult = await repository.listLocal();
      final existingList = switch (existingResult) {
        Ok(value: final items) => items,
        Err(:final failure) => throw DocumentPersistenceFailure(
          'Could not read existing collections: ${failure.message}',
          rolledBack: false,
          cause: failure,
        ),
      };

      _existingByName = {
        for (final c in existingList) c.name.trim().toLowerCase(): c,
      };
      _existingById = {for (final c in existingList) c.id: c};

      final bookmarkResult = await bookmarkSummaries();
      _validBookmarkIds = switch (bookmarkResult) {
        Ok(value: final bookmarks) => bookmarks.map((item) => item.id).toSet(),
        Err(:final failure) => throw DocumentPersistenceFailure(
          'Could not validate collection bookmark references: ${failure.message}',
          rolledBack: false,
          cause: failure,
        ),
      };
    } on Object {
      await rollbackTransaction();
      rethrow;
    }
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    if (!_inTransaction) {
      throw StateError('Cannot save chunk outside an active transaction');
    }
    final durableStaging = _durableStaging;
    if (durableStaging != null) {
      return durableStaging.saveJsonRows(
        rows.map(DocumentRowJsonCodec.encode).toList(growable: false),
      );
    }

    var chunkSaved = 0;
    await atomic.run(() async {
      for (var i = 0; i < rows.length; i++) {
        cancellationToken?.throwIfCancelled();
        final row = rows[i];

        final rawName = _extractString(row, 'name');
        final name = rawName.trim();
        if (name.isEmpty) continue;

        final icon = _extractIcon(row);
        final color = _extractColor(row);
        final bookmarkIds = _extractBookmarkIds(row);

        final unknownBookmarkIds = bookmarkIds
            .where((id) => !_validBookmarkIds.contains(id))
            .toList(growable: false);
        if (unknownBookmarkIds.isNotEmpty) {
          throw DocumentPersistenceFailure(
            'Collection "$name" references unknown bookmark ids: '
            '${unknownBookmarkIds.join(', ')}.',
          );
        }

        final normalizedName = name.toLowerCase();
        final match = _existingByName[normalizedName];

        if (match != null) {
          _duplicateCount++;
          switch (duplicatePolicy) {
            case DuplicatePolicy.skip:
              _skippedIds.add(match.id);
              chunkSaved++;

            case DuplicatePolicy.update:
              _originalsById.putIfAbsent(match.id, () => match);
              final mergedBookmarkIds = <String>{
                ...match.bookmarkIds,
                ...bookmarkIds,
              }.toList();

              final updateResult = await repository.update(
                match.id,
                CollectionInput(
                  name: match.name,
                  icon: icon.isNotEmpty ? icon : match.icon,
                  color: color != 0 ? color : match.color,
                  bookmarkIds: mergedBookmarkIds,
                ),
              );

              switch (updateResult) {
                case Ok(value: final updated):
                  _updatedIds.add(updated.id);
                  _existingByName[normalizedName] = updated;
                  _existingById[updated.id] = updated;
                  chunkSaved++;
                case Err(:final failure):
                  throw DocumentPersistenceFailure(
                    'Could not update collection "$name": ${failure.message}',
                    cause: failure,
                  );
              }

            case DuplicatePolicy.create:
              _assertCanCreate();
              final createResult = await repository.create(
                CollectionInput(
                  name: name,
                  icon: icon.isNotEmpty ? icon : 'folder',
                  color: color,
                  bookmarkIds: bookmarkIds,
                ),
              );

              switch (createResult) {
                case Ok(value: final created):
                  _createdIds.add(created.id);
                  _existingById[created.id] = created;
                  chunkSaved++;
                case Err(:final failure):
                  throw DocumentPersistenceFailure(
                    'Could not create collection "$name": ${failure.message}',
                    cause: failure,
                  );
              }
          }
        } else {
          // New collection
          _assertCanCreate();
          final createResult = await repository.create(
            CollectionInput(
              name: name,
              icon: icon.isNotEmpty ? icon : 'folder',
              color: color,
              bookmarkIds: bookmarkIds,
            ),
          );

          switch (createResult) {
            case Ok(value: final created):
              _createdIds.add(created.id);
              _existingByName[normalizedName] = created;
              _existingById[created.id] = created;
              chunkSaved++;
            case Err(:final failure):
              throw DocumentPersistenceFailure(
                'Could not create collection "$name": ${failure.message}',
                cause: failure,
              );
          }
        }
      }
    });

    _persistedCount += chunkSaved;
    return rows.length;
  }

  @override
  Future<void> commitTransaction() async {
    if (!_inTransaction) {
      throw StateError('Cannot commit without an active transaction');
    }
    final durableStaging = _durableStaging;
    if (durableStaging != null) {
      await durableStaging.commit(_applyDurableRow);
      if (_durableMutationOccurred) {
        final importRepository = repository;
        if (importRepository case CollectionsImportDirtyMarker marker) {
          marker.markImportDirty();
        }
      }
      if (repository case CollectionsImportBatchRepository batch) {
        batch.endImportBatch(successful: true);
      }
      _inTransaction = false;
      return;
    }
    if (repository is CollectionsImportBatchRepository) {
      (repository as CollectionsImportBatchRepository).endImportBatch(
        successful: true,
      );
    }
    _inTransaction = false;
  }

  @override
  Future<void> rollbackTransaction() async {
    if (!_inTransaction) return;
    final durableStaging = _durableStaging;
    if (durableStaging != null) {
      await durableStaging.rollback();
      if (repository case CollectionsImportBatchRepository batch) {
        batch.endImportBatch(successful: false);
      }
      _inTransaction = false;
      return;
    }
    final rollbackErrors = <String>[];
    for (final id in _createdIds) {
      try {
        final result = await repository.delete(id);
        if (result case Err(:final failure)) {
          rollbackErrors.add('Delete collection $id: ${failure.message}');
        }
      } on Object catch (error) {
        rollbackErrors.add('Delete collection $id: $error');
      }
    }
    _createdIds.clear();

    for (final original in _originalsById.values) {
      try {
        final result = await repository.update(
          original.id,
          CollectionInput(
            name: original.name,
            icon: original.icon,
            color: original.color,
            bookmarkIds: original.bookmarkIds,
          ),
        );
        if (result case Err(:final failure)) {
          rollbackErrors.add(
            'Restore collection ${original.id}: ${failure.message}',
          );
        }
      } on Object catch (error) {
        rollbackErrors.add('Restore collection ${original.id}: $error');
      }
    }
    _originalsById.clear();

    if (repository is CollectionsImportBatchRepository) {
      (repository as CollectionsImportBatchRepository).endImportBatch(
        successful: false,
      );
    }
    _inTransaction = false;
    if (rollbackErrors.isNotEmpty) {
      throw DocumentPersistenceFailure(
        'Import rollback was incomplete: ${rollbackErrors.join('; ')}',
        rolledBack: false,
      );
    }
  }

  void _applyDurableRow(String rowJson) {
    if (!_durableApplyStarted) {
      _refreshDurableSnapshot();
      _durableApplyStarted = true;
    }
    final row = DocumentRowJsonCodec.decode(rowJson);
    final box = store!.box<CollectionEntity>();
    final rawName = _extractString(row, 'name');
    final name = rawName.trim();
    if (name.isEmpty) return;
    final icon = _extractIcon(row);
    final color = _extractColor(row);
    final bookmarkIds = _extractBookmarkIds(row);
    final unknownBookmarkIds = bookmarkIds
        .where((id) => !_validBookmarkIds.contains(id))
        .toList(growable: false);
    if (unknownBookmarkIds.isNotEmpty) {
      throw DocumentPersistenceFailure(
        'Collection "$name" references unknown bookmark ids: '
        '${unknownBookmarkIds.join(', ')}.',
      );
    }

    final normalizedName = name.toLowerCase();
    final existing = _existingByName[normalizedName];
    CollectionEntity? entity;
    if (existing != null && duplicatePolicy == DuplicatePolicy.skip) {
      _duplicateCount++;
      _skippedIds.add(existing.id);
    } else if (existing != null && duplicatePolicy == DuplicatePolicy.update) {
      entity = _collectionEntitiesById[existing.id];
      if (entity == null) {
        throw StateError(
          'Collection entity ${existing.id} disappeared during import.',
        );
      }
      entity
        ..icon = icon.isNotEmpty ? icon : entity.icon
        ..color = color != 0 ? color : entity.color
        ..bookmarkIds = <String>{...entity.bookmarkIds, ...bookmarkIds}.toList()
        ..updatedAt = clock.now().toUtc();
      if (entity.syncState != SyncState.pendingCreate) {
        entity.syncState = SyncState.pendingUpdate;
      }
      box.put(entity);
      final updated = Collection(
        id: entity.uuid,
        name: entity.name,
        icon: entity.icon,
        color: entity.color,
        bookmarkIds: entity.bookmarkIds,
        createdAt: entity.createdAt,
        updatedAt: entity.updatedAt,
        isPendingSync: true,
      );
      _existingByName[normalizedName] = updated;
      _existingById[updated.id] = updated;
      _updatedIds.add(updated.id);
      _durableMutationOccurred = true;
    } else {
      _assertCanCreate();
      final now = clock.now().toUtc();
      entity = CollectionEntity(
        uuid: const Uuid().v4(),
        name: name,
        icon: icon.isNotEmpty ? icon : 'folder',
        color: color,
        bookmarkIds: bookmarkIds,
        createdAt: now,
        updatedAt: now,
        syncStateCode: SyncState.pendingCreate.code,
      );
      box.put(entity);
      _collectionEntitiesById[entity.uuid] = entity;
      final created = Collection(
        id: entity.uuid,
        name: entity.name,
        icon: entity.icon,
        color: entity.color,
        bookmarkIds: entity.bookmarkIds,
        createdAt: now,
        updatedAt: now,
        isPendingSync: true,
      );
      _createdIds.add(created.id);
      _existingById[created.id] = created;
      if (existing == null) _existingByName[normalizedName] = created;
      if (existing != null) _duplicateCount++;
      _durableMutationOccurred = true;
    }
    _persistedCount++;
  }

  bool _durableApplyStarted = false;

  void _refreshDurableSnapshot() {
    final store = this.store!;
    final collectionEntities = store.box<CollectionEntity>().getAll();
    _collectionEntitiesById = {
      for (final entity in collectionEntities)
        if (entity.syncState != SyncState.pendingDelete) entity.uuid: entity,
    };
    final visible = _collectionEntitiesById.values;
    _existingByName = {
      for (final entity in visible)
        entity.name.trim().toLowerCase(): Collection(
          id: entity.uuid,
          name: entity.name,
          icon: entity.icon,
          color: entity.color,
          bookmarkIds: entity.bookmarkIds,
          createdAt: entity.createdAt,
          updatedAt: entity.updatedAt,
          isPendingSync: entity.syncState.isPending,
          isConflicted: entity.syncState == SyncState.conflicted,
          isFailed: entity.syncState == SyncState.failed,
        ),
    };
    _existingById = {
      for (final value in _existingByName.values) value.id: value,
    };
    final bookmarks = store.box<BookmarkEntity>().getAll();
    _validBookmarkIds = {
      for (final bookmark in bookmarks)
        if (bookmark.syncState != SyncState.pendingDelete) bookmark.uuid,
    };
  }

  String _extractString(DocumentRow row, String columnId) {
    final direct = row.getValue(columnId);
    if (!direct.isNull) return direct.displayValue;
    for (final entry in columnMappings.entries) {
      if (entry.value == columnId) {
        final val = row.getValue(entry.key);
        if (!val.isNull) return val.displayValue;
      }
    }
    return '';
  }

  String _extractIcon(DocumentRow row) {
    final direct = _extractString(row, 'icon').trim();
    if (direct.isNotEmpty) return direct;
    return 'folder';
  }

  int _extractColor(DocumentRow row) {
    final val = row.getValue('color');
    if (val is IntDocumentValue) return val.value;
    final str = _extractString(row, 'color').trim();
    if (str.isEmpty) return 0;
    return int.tryParse(str) ?? 0;
  }

  List<String> _extractBookmarkIds(DocumentRow row) {
    final str = _extractString(row, 'bookmarkIds').trim();
    if (str.isEmpty) return const [];
    return str
        .split(RegExp('[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }
}
