import 'package:architecture/architecture.dart';
import 'package:clock/clock.dart';
import 'package:database/database.dart';
import 'package:document_engine/document_engine.dart';
import 'package:feature_collections/feature_collections.dart';
import 'package:rev_sync/rev_sync.dart';
import 'package:uuid/uuid.dart';

import '../entities/bookmark.dart';
import '../repositories/bookmarks_repository.dart';
import 'bookmark_url_validator.dart';

/// Transactional persistence adapter for streaming bookmarks import.
class BookmarksStreamingPersistenceAdapter implements ImportPersistenceAdapter {
  BookmarksStreamingPersistenceAdapter({
    required this.repository,
    required this.atomic,
    required this.duplicatePolicy,
    this.collectionsService,
    this.columnMappings = const {},
    this.store,
    this.jobId,
    this.maxNewCreates,
  });

  final BookmarksRepository repository;
  final AtomicWriteCoordinator atomic;
  final DuplicatePolicy duplicatePolicy;
  final CollectionsMembershipService? collectionsService;
  final Map<String, String> columnMappings;
  final Store? store;
  final String? jobId;
  final int? maxNewCreates;

  bool _inTransaction = false;
  Map<String, Bookmark> _existingByUrl = {};
  Map<String, Bookmark> _existingById = {};
  Map<String, Collection> _collectionsByName = {};
  Map<String, Collection> _collectionsById = {};
  Map<String, String> _externalToInternalCollectionIdMap = {};

  final List<String> _createdIds = [];
  final List<String> _createdCollectionIds = [];
  final Map<String, Bookmark> _originalBookmarksById = {};
  final Map<String, Collection> _originalCollectionsById = {};
  final List<String> _updatedIds = [];
  final List<String> _skippedIds = [];
  final List<String> _errors = [];
  int _persistedCount = 0;
  int _duplicateCount = 0;
  ObjectBoxImportStaging? _durableStaging;
  Map<String, BookmarkEntity> _bookmarkEntitiesById = {};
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
        'Quota exceeded: at most $cap new bookmarks can be created.',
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
    _durableApplyStarted = false;
    final durableStore = store;
    if (durableStore != null) {
      _durableStaging = ObjectBoxImportStaging(
        store: durableStore,
        atomic: atomic,
        jobId: jobId ?? const Uuid().v4(),
      );
      _bookmarkEntitiesById = {
        for (final entity in durableStore.box<BookmarkEntity>().getAll())
          if (entity.syncState != SyncState.pendingDelete) entity.uuid: entity,
      };
      _collectionEntitiesById = {
        for (final entity in durableStore.box<CollectionEntity>().getAll())
          if (entity.syncStateCode != SyncState.pendingDelete.code)
            entity.uuid: entity,
      };
    }

    if (repository is BookmarksImportBatchRepository) {
      (repository as BookmarksImportBatchRepository).beginImportBatch();
    }
    collectionsService?.beginImportBatch();

    // Cache existing items for fast, bounded lookup
    try {
      final existingResult = await repository.listLocal();
      final existingList = switch (existingResult) {
        Ok(value: final items) => items,
        Err(:final failure) => throw DocumentPersistenceFailure(
          'Could not read existing bookmarks: ${failure.message}',
          rolledBack: false,
          cause: failure,
        ),
      };

      _existingByUrl = <String, Bookmark>{
        for (final b in existingList) canonicalizeBookmarkUrl(b.url): b,
      };
      _existingById = <String, Bookmark>{for (final b in existingList) b.id: b};

      if (collectionsService != null) {
        final collectionsResult = await collectionsService!.listCollections();
        if (collectionsResult case Ok(value: final cols)) {
          _collectionsByName = {
            for (final c in cols) c.name.trim().toLowerCase(): c,
          };
          _collectionsById = {for (final c in cols) c.id: c};
        }
      }
      _externalToInternalCollectionIdMap = {};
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

        final title = _extractString(row, 'title').trim();
        final rawUrl = _extractString(row, 'url').trim();
        if (title.isEmpty || rawUrl.isEmpty) continue;

        final description = _extractString(row, 'description').trim();
        final tags = _extractList(row, 'tags');
        final imageUrls = _extractList(row, 'imageUrls');
        final videoUrl = _extractString(row, 'videoUrl').trim();
        final collectionRef = _extractString(row, 'collection').trim();

        final normalizedUrl = canonicalizeBookmarkUrl(rawUrl);
        final match = _existingByUrl[normalizedUrl];
        String? targetBookmarkId;

        if (match != null) {
          _duplicateCount++;
          switch (duplicatePolicy) {
            case DuplicatePolicy.skip:
              _skippedIds.add(match.id);
              targetBookmarkId = match.id;
              chunkSaved++;

            case DuplicatePolicy.update:
              _originalBookmarksById.putIfAbsent(match.id, () => match);
              final mergedTags = <String>{...match.tags, ...tags}.toList();
              final mergedImages = <String>{
                ...match.imageUrls,
                ...imageUrls,
              }.toList();

              final updateResult = await repository.update(
                match.id,
                BookmarkInput(
                  title: title.isNotEmpty ? title : match.title,
                  url: match.url,
                  description: description.isNotEmpty
                      ? description
                      : match.description,
                  tags: mergedTags,
                  imageUrls: mergedImages,
                  videoUrl: videoUrl.isNotEmpty ? videoUrl : match.videoUrl,
                ),
              );

              switch (updateResult) {
                case Ok(value: final updated):
                  _updatedIds.add(updated.id);
                  _existingByUrl[normalizedUrl] = updated;
                  _existingById[updated.id] = updated;
                  targetBookmarkId = updated.id;
                  chunkSaved++;
                case Err(:final failure):
                  throw DocumentPersistenceFailure(
                    'Could not update bookmark "${match.title}": ${failure.message}',
                    cause: failure,
                  );
              }

            case DuplicatePolicy.create:
              _assertCanCreate();
              final createResult = await repository.create(
                BookmarkInput(
                  title: title,
                  url: rawUrl,
                  description: description,
                  tags: tags,
                  imageUrls: imageUrls,
                  videoUrl: videoUrl.isNotEmpty ? videoUrl : null,
                ),
              );

              switch (createResult) {
                case Ok(value: final created):
                  _createdIds.add(created.id);
                  _existingById[created.id] = created;
                  targetBookmarkId = created.id;
                  chunkSaved++;
                case Err(:final failure):
                  throw DocumentPersistenceFailure(
                    'Could not create bookmark "$title": ${failure.message}',
                    cause: failure,
                  );
              }
          }
        } else {
          // New bookmark
          _assertCanCreate();
          final createResult = await repository.create(
            BookmarkInput(
              title: title,
              url: rawUrl,
              description: description,
              tags: tags,
              imageUrls: imageUrls,
              videoUrl: videoUrl.isNotEmpty ? videoUrl : null,
            ),
          );

          switch (createResult) {
            case Ok(value: final created):
              _createdIds.add(created.id);
              _existingByUrl[normalizedUrl] = created;
              _existingById[created.id] = created;
              targetBookmarkId = created.id;
              chunkSaved++;
            case Err(:final failure):
              throw DocumentPersistenceFailure(
                'Could not create bookmark "$title": ${failure.message}',
                cause: failure,
              );
          }
        }

        // Collection relationship wiring
        if (collectionRef.isNotEmpty && collectionsService != null) {
          final colKey = collectionRef.toLowerCase();
          var targetCol =
              _collectionsByName[colKey] ??
              _collectionsById[collectionRef] ??
              (_externalToInternalCollectionIdMap.containsKey(collectionRef)
                  ? _collectionsById[_externalToInternalCollectionIdMap[collectionRef]!]
                  : null);

          if (targetCol == null) {
            final newColResult = await collectionsService!.resolveForImport(
              collectionRef,
            );
            if (newColResult case Ok(value: final resolution)) {
              final newCol = resolution.collection;
              if (resolution.wasCreated) {
                _createdCollectionIds.add(newCol.id);
              } else {
                _originalCollectionsById.putIfAbsent(newCol.id, () => newCol);
              }
              final linkResult = await collectionsService!.addBookmark(
                newCol.id,
                targetBookmarkId,
              );
              if (linkResult case Ok(value: final linkedCol)) {
                targetCol = linkedCol;
                _collectionsByName[colKey] = linkedCol;
                _collectionsById[linkedCol.id] = linkedCol;
                _externalToInternalCollectionIdMap[collectionRef] =
                    linkedCol.id;
              } else if (linkResult case Err(:final failure)) {
                throw DocumentPersistenceFailure(
                  'Could not link bookmark "$title" to collection "${newCol.name}": ${failure.message}',
                  cause: failure,
                );
              }
            } else if (newColResult case Err(:final failure)) {
              throw DocumentPersistenceFailure(
                'Could not resolve collection "$collectionRef": ${failure.message}',
                cause: failure,
              );
            }
          } else {
            if (!targetCol.bookmarkIds.contains(targetBookmarkId)) {
              _originalCollectionsById.putIfAbsent(
                targetCol.id,
                () => targetCol!,
              );
              final linkResult = await collectionsService!.addBookmark(
                targetCol.id,
                targetBookmarkId,
              );
              if (linkResult case Ok(value: final linkedCol)) {
                _collectionsByName[colKey] = linkedCol;
                _collectionsById[linkedCol.id] = linkedCol;
              } else if (linkResult case Err(:final failure)) {
                throw DocumentPersistenceFailure(
                  'Could not link bookmark "$title" to collection "${targetCol.name}": ${failure.message}',
                  cause: failure,
                );
              }
            }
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
        final repository = this.repository;
        if (repository case BookmarksImportDirtyMarker marker) {
          marker.markImportDirty();
        }
        collectionsService?.markImportDirty();
      }
      if (repository case BookmarksImportBatchRepository batch) {
        batch.endImportBatch(successful: true);
      }
      collectionsService?.endImportBatch(successful: true);
      _inTransaction = false;
      return;
    }
    if (repository is BookmarksImportBatchRepository) {
      (repository as BookmarksImportBatchRepository).endImportBatch(
        successful: true,
      );
    }
    collectionsService?.endImportBatch(successful: true);
    _inTransaction = false;
  }

  @override
  Future<void> rollbackTransaction() async {
    if (!_inTransaction) return;
    final durableStaging = _durableStaging;
    if (durableStaging != null) {
      await durableStaging.rollback();
      if (repository case BookmarksImportBatchRepository batch) {
        batch.endImportBatch(successful: false);
      }
      collectionsService?.endImportBatch(successful: false);
      _inTransaction = false;
      return;
    }
    final rollbackErrors = <String>[];
    for (final id in _createdIds) {
      try {
        final result = await repository.delete(id);
        if (result case Err(:final failure)) {
          rollbackErrors.add('Delete bookmark $id: ${failure.message}');
        }
      } on Object catch (error) {
        rollbackErrors.add('Delete bookmark $id: $error');
      }
    }
    _createdIds.clear();

    for (final id in _createdCollectionIds) {
      try {
        final result = await collectionsService?.deleteForImport(id);
        if (result case Err(:final failure)) {
          rollbackErrors.add('Delete collection $id: ${failure.message}');
        }
      } on Object catch (error) {
        rollbackErrors.add('Delete collection $id: $error');
      }
    }
    _createdCollectionIds.clear();

    for (final original in _originalCollectionsById.values) {
      try {
        final result = await collectionsService?.restoreForImport(original);
        if (result case Err(:final failure)) {
          rollbackErrors.add(
            'Restore collection ${original.id}: ${failure.message}',
          );
        }
      } on Object catch (error) {
        rollbackErrors.add('Restore collection ${original.id}: $error');
      }
    }
    _originalCollectionsById.clear();

    for (final original in _originalBookmarksById.values) {
      try {
        final result = await repository.update(
          original.id,
          BookmarkInput(
            title: original.title,
            url: original.url,
            description: original.description,
            tags: original.tags,
            imageUrls: original.imageUrls,
            videoUrl: original.videoUrl,
          ),
        );
        if (result case Err(:final failure)) {
          rollbackErrors.add(
            'Restore bookmark ${original.id}: ${failure.message}',
          );
        }
      } on Object catch (error) {
        rollbackErrors.add('Restore bookmark ${original.id}: $error');
      }
    }
    _originalBookmarksById.clear();

    if (repository is BookmarksImportBatchRepository) {
      (repository as BookmarksImportBatchRepository).endImportBatch(
        successful: false,
      );
    }
    collectionsService?.endImportBatch(successful: false);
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
    final store = this.store!;
    final bookmarkBox = store.box<BookmarkEntity>();
    final collectionBox = store.box<CollectionEntity>();

    final title = _extractString(row, 'title').trim();
    final rawUrl = _extractString(row, 'url').trim();
    if (title.isEmpty || rawUrl.isEmpty) return;
    final description = _extractString(row, 'description').trim();
    final tags = _extractList(row, 'tags');
    final imageUrls = _extractList(row, 'imageUrls');
    final videoUrl = _extractString(row, 'videoUrl').trim();
    final collectionRef = _extractString(row, 'collection').trim();
    final normalizedUrl = canonicalizeBookmarkUrl(rawUrl);
    final existing = _existingByUrl[normalizedUrl];
    String? bookmarkId;

    if (existing != null && duplicatePolicy == DuplicatePolicy.skip) {
      _duplicateCount++;
      _skippedIds.add(existing.id);
      bookmarkId = existing.id;
    } else if (existing != null && duplicatePolicy == DuplicatePolicy.update) {
      final entity = _bookmarkEntitiesById[existing.id];
      if (entity == null) {
        throw StateError(
          'Bookmark entity ${existing.id} disappeared during import.',
        );
      }
      entity
        ..title = title.isNotEmpty ? title : entity.title
        ..description = description.isNotEmpty
            ? description
            : entity.description
        ..tags = <String>{...entity.tags, ...tags}.toList()
        ..imageUrls = <String>{...entity.imageUrls, ...imageUrls}.toList()
        ..videoUrl = videoUrl.isNotEmpty ? videoUrl : entity.videoUrl
        ..updatedAt = clock.now().toUtc();
      if (entity.syncState != SyncState.pendingCreate) {
        entity.syncState = SyncState.pendingUpdate;
      }
      bookmarkBox.put(entity);
      final updated = Bookmark(
        id: entity.uuid,
        title: entity.title,
        url: entity.url,
        description: entity.description,
        tags: entity.tags,
        imageUrls: entity.imageUrls,
        videoUrl: entity.videoUrl,
        createdAt: entity.createdAt,
        updatedAt: entity.updatedAt,
        isPendingSync: true,
      );
      _existingByUrl[normalizedUrl] = updated;
      _existingById[updated.id] = updated;
      _updatedIds.add(updated.id);
      bookmarkId = updated.id;
      _durableMutationOccurred = true;
    } else {
      _assertCanCreate();
      final now = clock.now().toUtc();
      final entity = BookmarkEntity(
        uuid: const Uuid().v4(),
        title: title,
        url: rawUrl,
        description: description,
        tags: tags,
        imageUrls: imageUrls,
        videoUrl: videoUrl.isEmpty ? null : videoUrl,
        createdAt: now,
        updatedAt: now,
        syncStateCode: SyncState.pendingCreate.code,
      );
      bookmarkBox.put(entity);
      _bookmarkEntitiesById[entity.uuid] = entity;
      final created = Bookmark(
        id: entity.uuid,
        title: title,
        url: rawUrl,
        description: description,
        tags: tags,
        imageUrls: imageUrls,
        videoUrl: entity.videoUrl,
        createdAt: now,
        updatedAt: now,
        isPendingSync: true,
      );
      _existingById[created.id] = created;
      if (existing == null) _existingByUrl[normalizedUrl] = created;
      _createdIds.add(created.id);
      bookmarkId = created.id;
      _durableMutationOccurred = true;
      if (existing != null) _duplicateCount++;
    }
    _persistedCount++;

    if (collectionRef.isEmpty || collectionsService == null) return;
    final nameKey = collectionRef.toLowerCase();
    var collection =
        _collectionsByName[nameKey] ??
        _collectionsById[collectionRef] ??
        (_externalToInternalCollectionIdMap[collectionRef] == null
            ? null
            : _collectionsById[_externalToInternalCollectionIdMap[collectionRef]!]);
    var collectionEntity = collection == null
        ? null
        : _collectionEntitiesById[collection.id];
    if (collection == null) {
      final now = clock.now().toUtc();
      collectionEntity = CollectionEntity(
        uuid: const Uuid().v4(),
        name: collectionRef,
        icon: Collection.defaultIcon,
        color: Collection.defaultColor,
        bookmarkIds: [bookmarkId],
        createdAt: now,
        updatedAt: now,
        syncStateCode: SyncState.pendingCreate.code,
      );
      collectionBox.put(collectionEntity);
      _collectionEntitiesById[collectionEntity.uuid] = collectionEntity;
      collection = Collection(
        id: collectionEntity.uuid,
        name: collectionEntity.name,
        icon: collectionEntity.icon,
        color: collectionEntity.color,
        bookmarkIds: collectionEntity.bookmarkIds,
        createdAt: now,
        updatedAt: now,
        isPendingSync: true,
      );
      _createdCollectionIds.add(collection.id);
      _durableMutationOccurred = true;
    } else if (!collection.bookmarkIds.contains(bookmarkId)) {
      if (collectionEntity == null) {
        throw StateError(
          'Collection entity ${collection.id} disappeared during import.',
        );
      }
      collectionEntity
        ..bookmarkIds = [...collectionEntity.bookmarkIds, bookmarkId]
        ..updatedAt = clock.now().toUtc();
      if (collectionEntity.syncState != SyncState.pendingCreate) {
        collectionEntity.syncState = SyncState.pendingUpdate;
      }
      collectionBox.put(collectionEntity);
      collection = Collection(
        id: collectionEntity.uuid,
        name: collectionEntity.name,
        icon: collectionEntity.icon,
        color: collectionEntity.color,
        bookmarkIds: collectionEntity.bookmarkIds,
        createdAt: collectionEntity.createdAt,
        updatedAt: collectionEntity.updatedAt,
        isPendingSync: true,
      );
      _durableMutationOccurred = true;
    }
    _collectionsByName[nameKey] = collection;
    _collectionsById[collection.id] = collection;
    _externalToInternalCollectionIdMap[collectionRef] = collection.id;
  }

  bool _durableApplyStarted = false;

  void _refreshDurableSnapshot() {
    final store = this.store!;
    final bookmarks = store.box<BookmarkEntity>().getAll().where(
      (entity) => entity.syncState != SyncState.pendingDelete,
    );
    _bookmarkEntitiesById = {
      for (final entity in bookmarks) entity.uuid: entity,
    };
    final bookmarkModels = _bookmarkEntitiesById.values.map(
      (entity) => Bookmark(
        id: entity.uuid,
        title: entity.title,
        url: entity.url,
        description: entity.description,
        tags: entity.tags,
        imageUrls: entity.imageUrls,
        videoUrl: entity.videoUrl,
        createdAt: entity.createdAt,
        updatedAt: entity.updatedAt,
        isPendingSync: entity.syncState.isPending,
        isConflicted: entity.syncState == SyncState.conflicted,
        isFailed: entity.syncState == SyncState.failed,
      ),
    );
    _existingById = {
      for (final bookmark in bookmarkModels) bookmark.id: bookmark,
    };
    _existingByUrl = {
      for (final bookmark in _existingById.values)
        canonicalizeBookmarkUrl(bookmark.url): bookmark,
    };

    final collections = store.box<CollectionEntity>().getAll().where(
      (entity) => entity.syncState != SyncState.pendingDelete,
    );
    _collectionEntitiesById = {
      for (final entity in collections) entity.uuid: entity,
    };
    final collectionModels = _collectionEntitiesById.values.map(
      (entity) => Collection(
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
    );
    _collectionsById = {
      for (final collection in collectionModels) collection.id: collection,
    };
    _collectionsByName = {
      for (final collection in _collectionsById.values)
        collection.name.trim().toLowerCase(): collection,
    };
    _externalToInternalCollectionIdMap = {};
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

  List<String> _extractList(DocumentRow row, String columnId) {
    final raw = _extractString(row, columnId).trim();
    if (raw.isEmpty) return const [];
    return raw
        .split(RegExp('[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }
}
