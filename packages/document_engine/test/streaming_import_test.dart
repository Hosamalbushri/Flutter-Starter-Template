import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:document_engine/document_engine.dart';
import 'package:test/test.dart';

void main() {
  late Directory directory;
  late File sourceFile;
  late ImportDefinition definition;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('streaming_test_');
    sourceFile = File('${directory.path}/input.csv');
    definition = ImportDefinition(
      targetDefinition: DocumentDefinition(
        id: 'streaming',
        title: 'Streaming',
        columns: [
          DocumentColumn.integer(
            id: 'id',
            label: 'id',
            isRequired: true,
            isUnique: true,
          ),
          DocumentColumn.text(
            id: 'name',
            label: 'name',
            isRequired: true,
          ),
        ],
      ),
    );
  });

  tearDown(() async {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  test('bounded queue applies producer backpressure', () async {
    final queue = BoundedAsyncQueue<int>(2);
    await queue.add(1);
    await queue.add(2);
    var thirdAdded = false;
    final third = queue.add(3).then((_) => thirdAdded = true);
    await Future<void>.delayed(Duration.zero);
    expect(thirdAdded, isFalse);
    expect(await queue.take(), 1);
    await third;
    expect(queue.maxDepth, 2);
    queue.close();
  });

  test(
    'streams 100,000 rows without building an ImportPlan list',
    () async {
      await _writeCsv(sourceFile, 100000);
      final persistence = _TransactionalCountingPersistence();
      final tracker = await FileStreamingDuplicateTracker.create();

      final result = await const StreamingImportPipeline().execute(
        source: FileStreamingImportSource(sourceFile.path),
        adapter: const CsvStreamingImportAdapter(),
        definition: definition,
        duplicateTracker: tracker,
        persistence: persistence,
        options: const StreamingImportOptions(
          queueCapacity: 4,
          persistenceBatchSize: 127,
        ),
      );

      expect(result.committed, isTrue);
      expect(result.persistedCount, 100000);
      expect(persistence.committedCount, 100000);
      expect(result.metrics.maxQueuedRows, lessThanOrEqualTo(127));
      expect(result.metrics.maxPersistenceBatchRows, lessThanOrEqualTo(127));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('streams fragmented JSON and keeps bounded batches', () async {
    final bytes = utf8.encode(
      '[{"id":1,"name":"عنصر 1"},{"id":2,"name":"Item 2"}]',
    );
    final result = await const StreamingImportPipeline().execute(
      source: _ChunkedMemorySource(bytes, chunkSize: 3),
      adapter: const JsonStreamingImportAdapter(),
      definition: definition,
      duplicateTracker: await FileStreamingDuplicateTracker.create(),
      persistence: _TransactionalCountingPersistence(),
      options: const StreamingImportOptions(
        queueCapacity: 1,
        persistenceBatchSize: 1,
      ),
    );

    expect(result.persistedCount, 2);
    expect(result.metrics.maxQueuedRows, lessThanOrEqualTo(1));
    expect(result.metrics.maxPersistenceBatchRows, 1);
  });

  test('inspects quoted CSV headers through the streaming decoder', () async {
    final headers = await const CsvStreamingImportAdapter().inspectHeaders(
      const _ChunkedMemorySource(
        [34, 102, 117, 108, 108, 44, 110, 97, 109, 101, 34, 44, 117, 114, 108],
        chunkSize: 2,
      ),
      definition,
    );

    expect(headers, ['full,name', 'url']);
  });

  test('streams UTF-8 BOM CSV with Arabic and English values', () async {
    await sourceFile.writeAsString('\uFEFFid,name\n1,عنصر\n2,Item\n');
    final result = await _run(
      sourceFile,
      definition,
      _TransactionalCountingPersistence(),
    );
    expect(result.persistedCount, 2);
  });

  test('rejects oversized CSV records before row decoding', () async {
    await sourceFile.writeAsString('id,name\n1,"1234\n5678"\n');
    final limitedDefinition = ImportDefinition(
      targetDefinition: definition.targetDefinition,
      maxRecordCharacters: 8,
    );

    await expectLater(
      _run(sourceFile, limitedDefinition, _TransactionalCountingPersistence()),
      throwsA(isA<DocumentValidationFailure>()),
    );
  });

  test('allows a quoted multiline CSV record within the size limit', () async {
    await sourceFile.writeAsString('id,name\n1,"multi\nline"\n');
    final limitedDefinition = ImportDefinition(
      targetDefinition: definition.targetDefinition,
      maxRecordCharacters: 20,
    );

    final result = await _run(
      sourceFile,
      limitedDefinition,
      _TransactionalCountingPersistence(),
    );

    expect(result.persistedCount, 1);
  });

  test('uses feature-specific duplicate normalization', () async {
    await sourceFile.writeAsString('id,name\n1,One\n01,Two\n');
    final result = await const StreamingImportPipeline().execute(
      source: FileStreamingImportSource(sourceFile.path),
      adapter: const CsvStreamingImportAdapter(),
      definition: definition,
      duplicateTracker: await FileStreamingDuplicateTracker.create(),
      persistence: _TransactionalCountingPersistence(),
      duplicateKeyNormalizer: (columnId, value) =>
          value.displayValue.replaceFirst(RegExp('^0+'), ''),
    );

    expect(result.duplicateCount, 1);
    expect(result.committed, isFalse);
  });

  test('rejects invalid XLSX input and closes resources', () async {
    final tracker = _CloseTrackingDuplicateTracker();
    await expectLater(
      const StreamingImportPipeline().execute(
        source: const _ChunkedMemorySource([1, 2, 3], chunkSize: 1),
        adapter: const XlsxStreamingImportAdapter(),
        definition: definition,
        duplicateTracker: tracker,
        persistence: _TransactionalCountingPersistence(),
      ),
      throwsA(isA<DocumentParseFailure>()),
    );
    expect(tracker.closed, isTrue);
  });

  test('rolls back when parsing fails after valid rows', () async {
    final persistence = _TransactionalCountingPersistence();

    await expectLater(
      const StreamingImportPipeline().execute(
        source: const _ChunkedMemorySource([], chunkSize: 1),
        adapter: const _FailingStreamingAdapter(),
        definition: definition,
        duplicateTracker: await FileStreamingDuplicateTracker.create(),
        persistence: persistence,
      ),
      throwsA(isA<DocumentParseFailure>()),
    );
    expect(persistence.committedCount, 0);
  });

  test(
    'does not open a transaction when validation rejects the import',
    () async {
      await sourceFile.writeAsString('id,name\n1,One\n1,Duplicate\n');
      final persistence = _TransactionalCountingPersistence();
      final result = await _run(sourceFile, definition, persistence);

      expect(result.committed, isFalse);
      expect(result.duplicateCount, 1);
      expect(persistence.beginCount, 0);
    },
  );

  test('rolls back database writes and retries without duplicates', () async {
    await _writeCsv(sourceFile, 1000);
    final persistence = _TransactionalCountingPersistence(failAtCount: 400);

    await expectLater(
      _run(sourceFile, definition, persistence),
      throwsStateError,
    );
    expect(persistence.committedCount, 0);
    expect(persistence.rollbackCount, 1);

    persistence.failAtCount = null;
    final retried = await _run(sourceFile, definition, persistence);
    expect(retried.persistedCount, 1000);
    expect(persistence.committedCount, 1000);
  });

  test('waits for an in-flight commit before resolving cancellation', () async {
    await _writeCsv(sourceFile, 100);
    final commitStarted = Completer<void>();
    final releaseCommit = Completer<void>();
    final persistence = _TransactionalCountingPersistence(
      commitStarted: commitStarted,
      releaseCommit: releaseCommit,
    );
    final token = CancellationToken();
    final operation = _run(
      sourceFile,
      definition,
      persistence,
      cancellationToken: token,
    );
    await commitStarted.future;
    token.cancel();
    var resolved = false;
    unawaited(operation.whenComplete(() => resolved = true));
    await Future<void>.delayed(Duration.zero);
    expect(resolved, isFalse);

    releaseCommit.complete();
    final result = await operation;
    expect(result.committed, isTrue);
    expect(persistence.committedCount, 100);
  });

  test('database uniqueness rejects a concurrent conflicting write', () async {
    await _writeCsv(sourceFile, 100);
    final persistence = _TransactionalCountingPersistence(
      concurrentConflictAtCommit: true,
    );

    await expectLater(
      _run(sourceFile, definition, persistence),
      throwsA(isA<StateError>()),
    );
    expect(persistence.committedCount, 0);
    expect(persistence.rollbackCount, 1);
  });
}

class _ChunkedMemorySource implements StreamingImportSource {
  const _ChunkedMemorySource(this.bytes, {required this.chunkSize});

  final List<int> bytes;
  final int chunkSize;

  @override
  int get byteLength => bytes.length;

  @override
  String? get filePath => null;

  @override
  Stream<List<int>> openRead() async* {
    for (var offset = 0; offset < bytes.length; offset += chunkSize) {
      yield bytes.sublist(offset, min(offset + chunkSize, bytes.length));
    }
  }
}

class _FailingStreamingAdapter implements StreamingImportAdapter {
  const _FailingStreamingAdapter();

  @override
  String get formatId => 'failure';

  @override
  bool get isFullyStreaming => true;

  @override
  Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async => const ['id', 'name'];

  @override
  Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async* {
    yield const RawImportRow(
      rowNumber: 1,
      values: {'id': 1, 'name': 'One'},
    );
    throw const DocumentParseFailure('synthetic parse failure');
  }
}

class _CloseTrackingDuplicateTracker implements StreamingDuplicateTracker {
  bool closed = false;

  @override
  void add(String namespace, String value) {}

  @override
  bool contains(String namespace, String value) => false;

  @override
  void close() => closed = true;
}

Future<StreamingImportResult> _run(
  File source,
  ImportDefinition definition,
  ImportPersistenceAdapter persistence, {
  CancellationToken? cancellationToken,
}) async => const StreamingImportPipeline().execute(
  source: FileStreamingImportSource(source.path),
  adapter: const CsvStreamingImportAdapter(),
  definition: definition,
  duplicateTracker: await FileStreamingDuplicateTracker.create(),
  persistence: persistence,
  options: const StreamingImportOptions(
    queueCapacity: 3,
    persistenceBatchSize: 100,
  ),
  cancellationToken: cancellationToken,
);

Future<void> _writeCsv(File file, int rows) async {
  final sink = file.openWrite()..writeln('id,name');
  for (var index = 0; index < rows; index++) {
    sink.writeln('$index,${index.isEven ? 'عنصر' : 'Item'} $index');
  }
  await sink.close();
}

class _TransactionalCountingPersistence implements ImportPersistenceAdapter {
  _TransactionalCountingPersistence({
    this.failAtCount,
    this.commitStarted,
    this.releaseCommit,
    this.concurrentConflictAtCommit = false,
  });

  int? failAtCount;
  final Completer<void>? commitStarted;
  final Completer<void>? releaseCommit;
  final bool concurrentConflictAtCommit;
  int committedCount = 0;
  int _stagedCount = 0;
  int beginCount = 0;
  int rollbackCount = 0;

  @override
  Future<void> beginTransaction() async {
    beginCount++;
    _stagedCount = 0;
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    _stagedCount += rows.length;
    if (failAtCount case final limit? when _stagedCount >= limit) {
      throw StateError('database write failed');
    }
    return rows.length;
  }

  @override
  Future<void> commitTransaction() async {
    commitStarted?.complete();
    await releaseCommit?.future;
    if (concurrentConflictAtCommit) {
      throw StateError('database unique constraint conflict');
    }
    committedCount += _stagedCount;
    _stagedCount = 0;
  }

  @override
  Future<void> rollbackTransaction() async {
    rollbackCount++;
    _stagedCount = 0;
  }
}
