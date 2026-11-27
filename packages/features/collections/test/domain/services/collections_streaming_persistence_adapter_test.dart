import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:feature_collections/feature_collections.dart';
import 'package:feature_collections/src/domain/repositories/collections_repository.dart';
import 'package:feature_collections/src/domain/services/collections_streaming_persistence_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../atomic.dart';

class _FakeBookmarkSummariesReader extends BookmarkSummariesReader {
  _FakeBookmarkSummariesReader(this.ids);
  final Set<String> ids;

  @override
  Future<Result<List<BookmarkSummary>>> call([
    NoParams param = noParams,
  ]) async =>
      Ok(
        ids
            .map(
              (id) => BookmarkSummary(
                id: id,
                title: id,
                url: 'https://example.com/$id',
                description: '',
                tags: const [],
              ),
            )
            .toList(),
      );
}

class _FakeCollectionsRepository implements CollectionsRepository {
  final Map<String, Collection> items = {};
  int idCounter = 1;
  bool shouldFailCreate = false;

  @override
  Future<Result<List<Collection>>> list() async => Ok(items.values.toList());

  @override
  Future<Result<List<Collection>>> listLocal() async => Ok(items.values.toList());

  @override
  Future<Result<Collection>> get(String id) async {
    final c = items[id];
    if (c == null) return const Err(NotFoundFailure('Not found'));
    return Ok(c);
  }

  @override
  Future<Result<Collection>> create(CollectionInput input) async {
    if (shouldFailCreate) {
      return const Err(UnknownFailure('Forced failure during collection creation'));
    }
    final now = DateTime.utc(2026, 1, 1);
    final id = 'col-${idCounter++}';
    final collection = Collection(
      id: id,
      name: input.name,
      icon: input.icon,
      color: input.color,
      bookmarkIds: List.of(input.bookmarkIds),
      createdAt: now,
      updatedAt: now,
    );
    items[id] = collection;
    return Ok(collection);
  }

  @override
  Future<Result<Collection>> update(String id, CollectionInput input) async {
    final existing = items[id];
    if (existing == null) return const Err(NotFoundFailure('Not found'));
    final updated = Collection(
      id: id,
      name: input.name,
      icon: input.icon,
      color: input.color,
      bookmarkIds: List.of(input.bookmarkIds),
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

DocumentRow _createCollectionRow(int index, String name, {String icon = 'folder', int color = 0xFF2196F3}) {
  return DocumentRow(
    index: index,
    cells: {
      'name': TextDocumentValue(name),
      'icon': TextDocumentValue(icon),
      'color': IntDocumentValue(color),
      'bookmarkIds': const TextDocumentValue(''),
    },
  );
}

void main() {
  group('CollectionsStreamingPersistenceAdapter', () {
    late _FakeCollectionsRepository repository;
    late _FakeBookmarkSummariesReader bookmarkReader;
    late TestAtomicWriteCoordinator atomic;

    setUp(() {
      repository = _FakeCollectionsRepository();
      bookmarkReader = _FakeBookmarkSummariesReader({});
      atomic = TestAtomicWriteCoordinator();
    });

    test('persists collections with DuplicatePolicy.skip', () async {
      final adapter = CollectionsStreamingPersistenceAdapter(
        repository: repository,
        bookmarkSummaries: bookmarkReader,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.skip,
      );

      await adapter.beginTransaction();
      final batch1 = [
        _createCollectionRow(1, 'Tech'),
        _createCollectionRow(2, 'Design'),
      ];
      final saved1 = await adapter.saveChunk(batch1);
      expect(saved1, 2);

      // Duplicate 'Tech'
      final batch2 = [
        _createCollectionRow(3, 'Tech'),
        _createCollectionRow(4, 'Science'),
      ];
      final saved2 = await adapter.saveChunk(batch2);
      expect(saved2, 2);

      await adapter.commitTransaction();

      expect(adapter.createdIds.length, 3);
      expect(adapter.skippedIds.length, 1);
      expect(repository.items.length, 3);
    });

    test('updates duplicate collections with DuplicatePolicy.update', () async {
      final adapter = CollectionsStreamingPersistenceAdapter(
        repository: repository,
        bookmarkSummaries: bookmarkReader,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.update,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createCollectionRow(1, 'Tech', icon: 'folder'),
      ]);

      await adapter.saveChunk([
        _createCollectionRow(2, 'Tech', icon: 'code'),
      ]);
      await adapter.commitTransaction();

      expect(adapter.createdIds.length, 1);
      expect(adapter.updatedIds.length, 1);
      expect(repository.items.length, 1);
      expect(repository.items.values.first.icon, 'code');
    });

    test('restores an updated existing collection on rollback', () async {
      await repository.create(
        const CollectionInput(
          name: 'Tech',
          icon: 'folder',
          color: 0xFF2196F3,
          bookmarkIds: ['bookmark-1'],
        ),
      );
      final existing = repository.items.values.single;
      final adapter = CollectionsStreamingPersistenceAdapter(
        repository: repository,
        bookmarkSummaries: bookmarkReader,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.update,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([_createCollectionRow(1, 'Tech', icon: 'code')]);
      await adapter.rollbackTransaction();

      expect(repository.items[existing.id]?.icon, 'folder');
      expect(repository.items[existing.id]?.bookmarkIds, ['bookmark-1']);
    });

    test('creates duplicates with DuplicatePolicy.create', () async {
      final adapter = CollectionsStreamingPersistenceAdapter(
        repository: repository,
        bookmarkSummaries: bookmarkReader,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.create,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createCollectionRow(1, 'Tech'),
        _createCollectionRow(2, 'Tech'),
      ]);
      await adapter.commitTransaction();

      expect(adapter.createdIds.length, 2);
      expect(repository.items.length, 2);
    });

    test('rolls back transaction cleanly on write failure', () async {
      final adapter = CollectionsStreamingPersistenceAdapter(
        repository: repository,
        bookmarkSummaries: bookmarkReader,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.skip,
      );

      await adapter.beginTransaction();
      await adapter.saveChunk([
        _createCollectionRow(1, 'Tech'),
      ]);

      repository.shouldFailCreate = true;
      expect(
        () => adapter.saveChunk([_createCollectionRow(2, 'Design')]),
        throwsA(isA<DocumentPersistenceFailure>()),
      );

      await adapter.rollbackTransaction();

      expect(repository.items.isEmpty, isTrue);
    });

    test('supports idempotent retry after failure', () async {
      final adapter = CollectionsStreamingPersistenceAdapter(
        repository: repository,
        bookmarkSummaries: bookmarkReader,
        atomic: atomic,
        duplicatePolicy: DuplicatePolicy.skip,
      );

      await adapter.beginTransaction();
      repository.shouldFailCreate = true;
      expect(
        () => adapter.saveChunk([_createCollectionRow(1, 'Tech')]),
        throwsA(isA<DocumentPersistenceFailure>()),
      );
      await adapter.rollbackTransaction();

      repository.shouldFailCreate = false;
      await adapter.beginTransaction();
      final saved = await adapter.saveChunk([
        _createCollectionRow(1, 'Tech'),
      ]);
      expect(saved, 1);
      await adapter.commitTransaction();

      expect(repository.items.length, 1);
    });
  });
}
