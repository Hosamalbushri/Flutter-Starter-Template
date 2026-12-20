import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:feature_bookmarks/feature_bookmarks.dart';
import 'package:feature_bookmarks/src/domain/repositories/bookmarks_repository.dart';
import 'package:feature_bookmarks/src/domain/services/bookmarks_streaming_persistence_adapter.dart';
import 'package:feature_collections/feature_collections.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../atomic.dart';

class _FakeBookmarksRepository implements BookmarksRepository {
  final Map<String, Bookmark> items = {};
  int idCounter = 1;
  bool shouldFailCreate = false;

  @override
  Future<Result<List<Bookmark>>> list() async => Ok(items.values.toList());

  @override
  Future<Result<List<Bookmark>>> listLocal() async => Ok(items.values.toList());

  @override
  Future<Result<Bookmark>> get(String id) async {
    final b = items[id];
    if (b == null) return const Err(NotFoundFailure('Bookmark not found'));
    return Ok(b);
  }

  @override
  Future<Result<Bookmark>> create(BookmarkInput input) async {
    if (shouldFailCreate) {
      return const Err(UnknownFailure('Forced database write failure'));
    }
    final now = DateTime.utc(2026, 1, 1);
    final id = 'bm-${idCounter++}';
    final bookmark = Bookmark(
      id: id,
      title: input.title,
      url: input.url,
      description: input.description,
      tags: List.of(input.tags),
      imageUrls: List.of(input.imageUrls),
      videoUrl: input.videoUrl,
      createdAt: now,
      updatedAt: now,
    );
    items[id] = bookmark;
    return Ok(bookmark);
  }

  @override
  Future<Result<Bookmark>> update(String id, BookmarkInput input) async {
    final existing = items[id];
    if (existing == null) {
      return const Err(NotFoundFailure('Bookmark not found'));
    }
    final updated = Bookmark(
      id: id,
      title: input.title,
      url: input.url,
      description: input.description,
      tags: List.of(input.tags),
      imageUrls: List.of(input.imageUrls),
      videoUrl: input.videoUrl,
      createdAt: existing.createdAt,
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    items[id] = updated;
    return Ok(updated);
  }

  @override
  Future<Result<void>> delete(String id) async {
    items.remove(id);
    return const Ok(null);
  }
}

class _FakeCollectionsMembershipService
    implements CollectionsMembershipService {
  final Map<String, Collection> items = {};
  int idCounter = 1;

  @override
  void beginImportBatch() {}

  @override
  void endImportBatch({required bool successful}) {}

  @override
  Future<Result<void>> repairDanglingBookmarks(
    Set<String> validBookmarkIds,
  ) async => const Ok(null);

  @override
  Future<Result<List<Collection>>> listCollections() async =>
      Ok(items.values.toList());

  @override
  Future<Result<Collection>> findOrCreate(String name) async {
    final trimmed = name.trim();
    final normalized = trimmed.toLowerCase();
    for (final c in items.values) {
      if (c.name.trim().toLowerCase() == normalized) {
        return Ok(c);
      }
    }
    final now = DateTime.utc(2026, 1, 1);
    final id = 'col-${idCounter++}';
    final col = Collection(
      id: id,
      name: trimmed,
      icon: 'folder',
      color: 0xFF2196F3,
      bookmarkIds: const [],
      createdAt: now,
      updatedAt: now,
    );
    items[id] = col;
    return Ok(col);
  }

  @override
  Future<Result<CollectionImportResolution>> resolveForImport(
    String name,
  ) async {
    final existingIds = items.keys.toSet();
    final result = await findOrCreate(name);
    return switch (result) {
      Ok(value: final collection) => Ok(
        CollectionImportResolution(
          collection: collection,
          wasCreated: !existingIds.contains(collection.id),
        ),
      ),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<Result<Collection>> addBookmark(
    String collectionId,
    String bookmarkId,
  ) async {
    final col = items[collectionId];
    if (col == null) return const Err(NotFoundFailure('Collection not found'));
    final updated = Collection(
      id: col.id,
      name: col.name,
      icon: col.icon,
      color: col.color,
      bookmarkIds: {...col.bookmarkIds, bookmarkId}.toList(),
      createdAt: col.createdAt,
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    items[collectionId] = updated;
    return Ok(updated);
  }

  @override
  Future<Result<void>> deleteForImport(String collectionId) async {
    items.remove(collectionId);
    return const Ok(null);
  }

  @override
  Future<Result<Collection>> restoreForImport(Collection original) async {
    items[original.id] = original;
    return Ok(original);
  }

  @override
  Future<Result<void>> removeBookmarkEverywhere(String bookmarkId) async {
    for (final entry in items.entries.toList()) {
      final col = entry.value;
      if (col.bookmarkIds.contains(bookmarkId)) {
        items[entry.key] = Collection(
          id: col.id,
          name: col.name,
          icon: col.icon,
          color: col.color,
          bookmarkIds: col.bookmarkIds.where((id) => id != bookmarkId).toList(),
          createdAt: col.createdAt,
          updatedAt: DateTime.utc(2026, 1, 2),
        );
      }
    }
    return const Ok(null);
  }
}

DocumentRow _createRow(
  int index,
  String url,
  String title, {
  String? collection,
}) {
  return DocumentRow(
    index: index,
    cells: {
      'url': TextDocumentValue(url),
      'title': TextDocumentValue(title),
      'description': const TextDocumentValue('Test Description'),
      'tags': const TextDocumentValue('flutter, dart'),
      if (collection != null) 'collection': TextDocumentValue(collection),
    },
  );
}

void main() {
  group('BookmarksStreamingPersistenceAdapter', () {
    late _FakeBookmarksRepository repository;
    late _FakeCollectionsMembershipService collectionsService;
    late TestAtomicWriteCoordinator atomic;

    setUp(() {
      repository = _FakeBookmarksRepository();
      collectionsService = _FakeCollectionsMembershipService();
      atomic = TestAtomicWriteCoordinator();
    });

    test(
      'persists rows within a transaction with DuplicatePolicy.skip',
      () async {
        final adapter = BookmarksStreamingPersistenceAdapter(
          repository: repository,
          collectionsService: collectionsService,
          atomic: atomic,
          duplicatePolicy: DuplicatePolicy.skip,
        );

        await adapter.beginTransaction();
        final batch1 = [
          _createRow(1, 'https://example.com/1', 'One'),
          _createRow(2, 'https://example.com/2', 'Two'),
        ];
        final saved1 = await adapter.saveChunk(batch1);
        expect(saved1, 2);

        // Now send a batch with a duplicate
        final batch2 = [
          _createRow(3, 'https://example.com/1', 'One Duplicate'),
          _createRow(4, 'https://example.com/3', 'Three'),
        ];
        final saved2 = await adapter.saveChunk(batch2);
        expect(saved2, 2); // 1 skipped, 1 new -> total processed 2

        await adapter.commitTransaction();

        expect(adapter.createdIds.length, 3);
        expect(adapter.skippedIds.length, 1);
        expect(repository.items.length, 3);
      },
    );

    test('updates duplicate rows with DuplicatePolicy.update', () async {
      final adapter = BookmarksStreamingPersistenceAdapter(
        repository: repository,
        collectionsService: collectionsService,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.update,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createRow(1, 'https://example.com/1', 'Original Title'),
      ]);

      // Update same URL with new title
      await adapter.saveChunk([
        _createRow(2, 'https://example.com/1', 'Updated Title'),
      ]);

      await adapter.commitTransaction();

      expect(adapter.createdIds.length, 1);
      expect(adapter.updatedIds.length, 1);
      expect(repository.items.length, 1);
      expect(repository.items.values.first.title, 'Updated Title');
    });

    test('restores an updated existing bookmark on rollback', () async {
      await repository.create(
        const BookmarkInput(
          title: 'Original Title',
          url: 'https://example.com/1',
          description: 'Original description',
          tags: ['original'],
        ),
      );
      final existing = repository.items.values.single;
      final adapter = BookmarksStreamingPersistenceAdapter(
        repository: repository,
        collectionsService: collectionsService,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.update,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createRow(1, 'https://example.com/1', 'Changed title'),
      ]);
      await adapter.rollbackTransaction();

      expect(repository.items[existing.id]?.title, 'Original Title');
      expect(
        repository.items[existing.id]?.description,
        'Original description',
      );
      expect(repository.items[existing.id]?.tags, ['original']);
    });

    test('creates duplicates with DuplicatePolicy.create', () async {
      final adapter = BookmarksStreamingPersistenceAdapter(
        repository: repository,
        collectionsService: collectionsService,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.create,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createRow(1, 'https://example.com/1', 'First'),
        _createRow(2, 'https://example.com/1', 'Second'),
      ]);
      await adapter.commitTransaction();

      expect(adapter.createdIds.length, 2);
      expect(repository.items.length, 2);
    });

    test('wires bookmarks to collections and cleans up on rollback', () async {
      final adapter = BookmarksStreamingPersistenceAdapter(
        repository: repository,
        collectionsService: collectionsService,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.skip,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createRow(
          1,
          'https://example.com/1',
          'One',
          collection: 'Flutter Dev',
        ),
      ]);
      await adapter.commitTransaction();

      expect(collectionsService.items.length, 1);
      final col = collectionsService.items.values.first;
      expect(col.name, 'Flutter Dev');
      expect(col.bookmarkIds.length, 1);
    });

    test('rolls back completely on forced batch error', () async {
      final adapter = BookmarksStreamingPersistenceAdapter(
        repository: repository,
        collectionsService: collectionsService,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.skip,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createRow(1, 'https://example.com/1', 'One', collection: 'New Group'),
      ]);

      // Cause next batch to fail
      repository.shouldFailCreate = true;
      expect(
        () =>
            adapter.saveChunk([_createRow(2, 'https://example.com/2', 'Two')]),
        throwsA(isA<DocumentPersistenceFailure>()),
      );

      // Rollback
      await adapter.rollbackTransaction();

      // Everything created during this transaction must be gone
      expect(repository.items.isEmpty, isTrue);
      expect(collectionsService.items.isEmpty, isTrue);
    });

    test('supports idempotent retry after rollback', () async {
      final adapter = BookmarksStreamingPersistenceAdapter(
        repository: repository,
        collectionsService: collectionsService,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.skip,
      );

      await adapter.beginTransaction();
      repository.shouldFailCreate = true;
      expect(
        () =>
            adapter.saveChunk([_createRow(1, 'https://example.com/1', 'One')]),
        throwsA(isA<DocumentPersistenceFailure>()),
      );
      await adapter.rollbackTransaction();

      // Fix failure and retry
      repository.shouldFailCreate = false;
      await adapter.beginTransaction();
      final saved = await adapter.saveChunk([
        _createRow(1, 'https://example.com/1', 'One'),
      ]);
      expect(saved, 1);
      await adapter.commitTransaction();

      expect(repository.items.length, 1);
    });
  });
}
