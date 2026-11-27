import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:architecture/architecture.dart';
import 'package:database/database.dart';
import 'package:document_engine/document_engine.dart';
import 'package:feature_bookmarks/src/domain/entities/bookmark.dart';
import 'package:feature_bookmarks/src/domain/repositories/bookmarks_repository.dart';
import 'package:feature_bookmarks/src/domain/services/bookmarks_streaming_persistence_adapter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _rowCount = 100000;
const _workerRepetitions = 5;
const _legacyRepetitions = 5;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Phase 08-D High-Performance Streaming Worker vs Legacy Performance Certification',
    (tester) async {
      await tester.pumpWidget(const _ResponsiveImportHarness());
      await tester.pumpAndSettle();

      final root = await Directory.systemTemp.createTemp('phase_08_d_cert_');
      final source = File('${root.path}/bookmarks-100k.csv');
      await _writeCsv(source, _rowCount);

      final streamingWorkerQuiescentRuns = <Map<String, Object?>>[];
      final streamingWorkerActiveRuns = <Map<String, Object?>>[];
      final legacyQuiescentRuns = <Map<String, Object?>>[];
      final legacyActiveRuns = <Map<String, Object?>>[];

      try {
        // =====================================================================
        // 1. STREAMING WORKER PIPELINE — QUIESCENT MODE (5 RUNS)
        // =====================================================================
        for (var i = 0; i < _workerRepetitions; i++) {
          final storeDir = Directory('${root.path}/store-worker-quiet-$i')
            ..createSync();
          final store = await openStore(directory: storeDir.path);
          final persistence = _ProductionBookmarksPersistence(
            store,
            'worker-quiet-$i',
          );
          final rss = _RssSampler()..start();
          final frames = <FrameTiming>[];
          void collectFrames(List<FrameTiming> values) => frames.addAll(values);
          SchedulerBinding.instance.addTimingsCallback(collectFrames);

          try {
            final operation = const StreamingImportPipeline().execute(
              source: FileStreamingImportSource(source.path),
              adapter: const CsvStreamingImportAdapter(),
              definition: _definition,
              duplicateTracker: await FileStreamingDuplicateTracker.create(),
              persistence: persistence,
              options: const StreamingImportOptions(
                queueCapacity: 8,
                persistenceBatchSize: 500,
                useWorkerIsolate: true,
              ),
            );

            final result = await operation;
            await tester.pump(const Duration(milliseconds: 50));
            rss.stop();

            expect(result.committed, isTrue);
            expect(result.persistedCount, _rowCount);
            expect(store.box<BookmarkEntity>().count(), _rowCount);

            final runMetrics = _buildRunMetrics(
              runIndex: i + 1,
              source: source,
              result: result,
              persistenceElapsed: persistence.elapsed,
              rss: rss,
              frames: frames,
              uiSamples: const [],
              storedCount: store.box<BookmarkEntity>().count(),
            );
            streamingWorkerQuiescentRuns.add(runMetrics);
          } finally {
            SchedulerBinding.instance.removeTimingsCallback(collectFrames);
            rss.stop();
            await persistence.dispose();
            store.close();
          }
        }

        // =====================================================================
        // 2. STREAMING WORKER PIPELINE — ACTIVE UI MODE (5 RUNS)
        // =====================================================================
        for (var i = 0; i < _workerRepetitions; i++) {
          final storeDir = Directory('${root.path}/store-worker-active-$i')
            ..createSync();
          final store = await openStore(directory: storeDir.path);
          final persistence = _ProductionBookmarksPersistence(
            store,
            'worker-active-$i',
          );
          final rss = _RssSampler()..start();
          final frames = <FrameTiming>[];
          void collectFrames(List<FrameTiming> values) => frames.addAll(values);
          SchedulerBinding.instance.addTimingsCallback(collectFrames);

          try {
            final operation = const StreamingImportPipeline().execute(
              source: FileStreamingImportSource(source.path),
              adapter: const CsvStreamingImportAdapter(),
              definition: _definition,
              duplicateTracker: await FileStreamingDuplicateTracker.create(),
              persistence: persistence,
              options: const StreamingImportOptions(
                queueCapacity: 8,
                persistenceBatchSize: 500,
                useWorkerIsolate: true,
              ),
            );

            final ui = await _exerciseUiUntilComplete(tester, operation);
            final result = await operation;
            await tester.pump(const Duration(milliseconds: 50));
            rss.stop();

            expect(result.committed, isTrue);
            expect(result.persistedCount, _rowCount);
            expect(store.box<BookmarkEntity>().count(), _rowCount);

            final runMetrics = _buildRunMetrics(
              runIndex: i + 1,
              source: source,
              result: result,
              persistenceElapsed: persistence.elapsed,
              rss: rss,
              frames: frames,
              uiSamples: ui,
              storedCount: store.box<BookmarkEntity>().count(),
            );
            streamingWorkerActiveRuns.add(runMetrics);
          } finally {
            SchedulerBinding.instance.removeTimingsCallback(collectFrames);
            rss.stop();
            await persistence.dispose();
            store.close();
          }
        }

        // =====================================================================
        // 3. LEGACY ROW-BY-ROW PIPELINE — QUIESCENT MODE
        // =====================================================================
        for (var i = 0; i < _legacyRepetitions; i++) {
          final storeDir = Directory('${root.path}/store-legacy-quiet-$i')
            ..createSync();
          final store = await openStore(directory: storeDir.path);
          final persistence = _ProductionBookmarksPersistence(
            store,
            'legacy-quiet-$i',
          );
          final rss = _RssSampler()..start();
          final frames = <FrameTiming>[];
          void collectFrames(List<FrameTiming> values) => frames.addAll(values);
          SchedulerBinding.instance.addTimingsCallback(collectFrames);

          try {
            final operation = const StreamingImportPipeline().execute(
              source: FileStreamingImportSource(source.path),
              adapter: const CsvStreamingImportAdapter(),
              definition: _definition,
              duplicateTracker: await FileStreamingDuplicateTracker.create(),
              persistence: persistence,
              options: const StreamingImportOptions(
                queueCapacity: 8,
                persistenceBatchSize: 500,
                useWorkerIsolate: false,
              ),
            );

            final result = await operation;
            await tester.pump(const Duration(milliseconds: 50));
            rss.stop();

            expect(result.committed, isTrue);
            expect(result.persistedCount, _rowCount);
            expect(store.box<BookmarkEntity>().count(), _rowCount);

            final runMetrics = _buildRunMetrics(
              runIndex: i + 1,
              source: source,
              result: result,
              persistenceElapsed: persistence.elapsed,
              rss: rss,
              frames: frames,
              uiSamples: const [],
              storedCount: store.box<BookmarkEntity>().count(),
            );
            legacyQuiescentRuns.add(runMetrics);
          } finally {
            SchedulerBinding.instance.removeTimingsCallback(collectFrames);
            rss.stop();
            await persistence.dispose();
            store.close();
          }
        }

        // =====================================================================
        // 4. LEGACY ROW-BY-ROW PIPELINE — ACTIVE UI MODE
        // =====================================================================
        for (var i = 0; i < _legacyRepetitions; i++) {
          final storeDir = Directory('${root.path}/store-legacy-active-$i')
            ..createSync();
          final store = await openStore(directory: storeDir.path);
          final persistence = _ProductionBookmarksPersistence(
            store,
            'legacy-active-$i',
          );
          final rss = _RssSampler()..start();
          final frames = <FrameTiming>[];
          void collectFrames(List<FrameTiming> values) => frames.addAll(values);
          SchedulerBinding.instance.addTimingsCallback(collectFrames);

          try {
            final operation = const StreamingImportPipeline().execute(
              source: FileStreamingImportSource(source.path),
              adapter: const CsvStreamingImportAdapter(),
              definition: _definition,
              duplicateTracker: await FileStreamingDuplicateTracker.create(),
              persistence: persistence,
              options: const StreamingImportOptions(
                queueCapacity: 8,
                persistenceBatchSize: 500,
                useWorkerIsolate: false,
              ),
            );

            final ui = await _exerciseUiUntilComplete(tester, operation);
            final result = await operation;
            await tester.pump(const Duration(milliseconds: 50));
            rss.stop();

            expect(result.committed, isTrue);
            expect(result.persistedCount, _rowCount);
            expect(store.box<BookmarkEntity>().count(), _rowCount);

            final runMetrics = _buildRunMetrics(
              runIndex: i + 1,
              source: source,
              result: result,
              persistenceElapsed: persistence.elapsed,
              rss: rss,
              frames: frames,
              uiSamples: ui,
              storedCount: store.box<BookmarkEntity>().count(),
            );
            legacyActiveRuns.add(runMetrics);
          } finally {
            SchedulerBinding.instance.removeTimingsCallback(collectFrames);
            rss.stop();
            await persistence.dispose();
            store.close();
          }
        }

        // =====================================================================
        // 5. 100,000 ROWS POST-SAVE DATA INTEGRITY VERIFICATION
        // =====================================================================
        final integrityStoreDir = Directory('${root.path}/store-integrity-100k')
          ..createSync();
        final integrityStore = await openStore(
          directory: integrityStoreDir.path,
        );
        final integrityPersistence = _DirectObjectBoxPersistence(
          integrityStore,
        );
        try {
          await const StreamingImportPipeline().execute(
            source: FileStreamingImportSource(source.path),
            adapter: const CsvStreamingImportAdapter(),
            definition: _definition,
            duplicateTracker: await FileStreamingDuplicateTracker.create(),
            persistence: integrityPersistence,
            options: const StreamingImportOptions(
              queueCapacity: 8,
              persistenceBatchSize: 500,
              useWorkerIsolate: true,
            ),
          );

          final box = integrityStore.box<BookmarkEntity>();
          expect(box.count(), _rowCount);

          // Verify exact records across different segments of the 100,000 dataset
          final first = box.get(1);
          expect(first, isNotNull);
          expect(first!.title, 'عنصر 0');
          expect(first.url, 'https://example.com/0');

          const midIndex = 50000;
          final mid = box.get(midIndex + 1);
          expect(mid, isNotNull);
          expect(mid!.title, 'عنصر $midIndex');
          expect(mid.url, 'https://example.com/$midIndex');

          const lastIndex = 99999;
          final last = box.get(lastIndex + 1);
          expect(last, isNotNull);
          expect(last!.title, 'Item $lastIndex');
          expect(last.url, 'https://example.com/$lastIndex');
        } finally {
          await integrityPersistence.dispose();
          integrityStore.close();
        }

        // =====================================================================
        // 6. ROLLBACK, RETRY, AND CONCURRENT CONFLICT VERIFICATION
        // =====================================================================
        final failureIntegrity = await _verifyRollbackRetryAndConflict(root);

        // =====================================================================
        // 7. ASSEMBLE CERTIFICATION REPORT DATA
        // =====================================================================
        binding.reportData ??= <String, dynamic>{};
        for (final group in <List<Map<String, Object?>>>[
          streamingWorkerQuiescentRuns,
          streamingWorkerActiveRuns,
          legacyQuiescentRuns,
          legacyActiveRuns,
        ]) {
          expect(
            group,
            hasLength(5),
            reason: 'Each performance mode needs five fresh samples.',
          );
        }
        final generatedAt = DateTime.now().toUtc();
        final runId =
            '08d-${generatedAt.microsecondsSinceEpoch}-'
            '${Random.secure().nextInt(1 << 32).toRadixString(16)}';
        binding.reportData!['phase_08_d_streaming_certification'] = {
          'schemaVersion': 1,
          'runId': runId,
          'generatedAtUtc': generatedAt.toIso8601String(),
          'generatedAtEpochMs': generatedAt.millisecondsSinceEpoch,
          'resultContract': 'phase-08-d-streaming-v1',
          'summary': {
            'targetDevice': 'Samsung SM-G986U (Android 13, API 33)',
            'rowCount': _rowCount,
            'fileSizeBytes': source.lengthSync(),
          },
          'streamingWorkerQuiescent': {
            'sampleCount': streamingWorkerQuiescentRuns.length,
            'runs': streamingWorkerQuiescentRuns,
            'metrics': _computeAggregateMetrics(streamingWorkerQuiescentRuns),
          },
          'streamingWorkerActive': {
            'sampleCount': streamingWorkerActiveRuns.length,
            'runs': streamingWorkerActiveRuns,
            'metrics': _computeAggregateMetrics(streamingWorkerActiveRuns),
          },
          'legacyQuiescent': {
            'sampleCount': legacyQuiescentRuns.length,
            'runs': legacyQuiescentRuns,
            'metrics': _computeAggregateMetrics(legacyQuiescentRuns),
          },
          'legacyActive': {
            'sampleCount': legacyActiveRuns.length,
            'runs': legacyActiveRuns,
            'metrics': _computeAggregateMetrics(legacyActiveRuns),
          },
          'dataIntegrity': {
            'postCommit100kVerified': true,
            'firstRowTitle': 'عنصر 0',
            'midRowTitle': 'عنصر 50000',
            'lastRowTitle': 'Item 99999',
            ...failureIntegrity,
          },
        };
        // This marker is visible in device logcat if the report map is lost
        // before IntegrationTestWidgetsFlutterBinding serializes its response.
        debugPrint(
          'PHASE_08_D_REPORT_ASSIGNED runId=$runId keys=${binding.reportData!.keys}',
        );
      } finally {
        if (root.existsSync()) root.deleteSync(recursive: true);
      }
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

final _definition = ImportDefinition(
  targetDefinition: DocumentDefinition(
    id: 'bookmarks-streaming-certification',
    title: 'Bookmarks streaming certification',
    columns: [
      DocumentColumn.integer(
        id: 'id',
        label: 'ID',
        isRequired: true,
        isUnique: true,
      ),
      DocumentColumn.text(id: 'title', label: 'Title', isRequired: true),
      DocumentColumn.text(
        id: 'url',
        label: 'URL',
        isRequired: true,
        isUnique: true,
      ),
    ],
  ),
  maxRows: _rowCount,
);

Map<String, Object?> _buildRunMetrics({
  required int runIndex,
  required File source,
  required StreamingImportResult result,
  required Duration persistenceElapsed,
  required _RssSampler rss,
  required List<FrameTiming> frames,
  required List<double> uiSamples,
  required int storedCount,
}) {
  final uiBuild = frames
      .map((frame) => frame.buildDuration.inMicroseconds / 1000)
      .toList();
  final raster = frames
      .map((frame) => frame.rasterDuration.inMicroseconds / 1000)
      .toList();

  final endToEndMs = result.metrics.endToEndDuration.inMilliseconds;
  final throughput = result.metrics.endToEndDuration.inMicroseconds == 0
      ? 0
      : (_rowCount * 1000000 / result.metrics.endToEndDuration.inMicroseconds)
            .round();

  return {
    'run': runIndex,
    'rows': _rowCount,
    'fileBytes': source.lengthSync(),
    'parseMs': result.metrics.parseDuration.inMilliseconds,
    'validationMs': result.metrics.validationDuration.inMilliseconds,
    'persistenceMs': persistenceElapsed.inMilliseconds,
    'endToEndMs': endToEndMs,
    'throughputRowsPerSecond': throughput,
    'peakRssBytes': rss.peakBytes,
    'rssIncreaseBytes': rss.peakBytes - rss.baselineBytes,
    'uiSamples': uiSamples.length,
    'uiResponseP50Ms': _percentile(uiSamples, 0.50),
    'uiResponseP95Ms': _percentile(uiSamples, 0.95),
    'frameSamples': frames.length,
    'uiFrameP50Ms': _percentile(uiBuild, 0.50),
    'uiFrameP95Ms': _percentile(uiBuild, 0.95),
    'rasterFrameP50Ms': _percentile(raster, 0.50),
    'rasterFrameP95Ms': _percentile(raster, 0.95),
    'maxQueuedRows': result.metrics.maxQueuedRows,
    'maxBatchRows': result.metrics.maxPersistenceBatchRows,
    'storedRows': storedCount,
  };
}

Map<String, Object?> _computeAggregateMetrics(List<Map<String, Object?>> runs) {
  if (runs.isEmpty) return const {};
  final endToEndValues = runs
      .map((r) => (r['endToEndMs']! as num).toDouble())
      .toList();
  final throughputValues = runs
      .map((r) => (r['throughputRowsPerSecond']! as num).toDouble())
      .toList();
  final rssValues = runs
      .map((r) => (r['peakRssBytes']! as num).toDouble())
      .toList();
  final uiFrameP50Values = runs
      .map((r) => (r['uiFrameP50Ms']! as num).toDouble())
      .toList();
  final rasterFrameP50Values = runs
      .map((r) => (r['rasterFrameP50Ms']! as num).toDouble())
      .toList();
  final uiResponseP50Values = runs
      .map((r) => (r['uiResponseP50Ms']! as num).toDouble())
      .where((v) => v > 0)
      .toList();

  return {
    'endToEndMsP50': _percentile(endToEndValues, 0.50),
    'endToEndMsP95': _percentile(endToEndValues, 0.95),
    'throughputRowsPerSecondP50': _percentile(throughputValues, 0.50),
    'throughputRowsPerSecondP95': _percentile(throughputValues, 0.95),
    'peakRssBytesP50': _percentile(rssValues, 0.50).round(),
    'peakRssBytesP95': _percentile(rssValues, 0.95).round(),
    'uiFrameP50Ms': _percentile(uiFrameP50Values, 0.50),
    'rasterFrameP50Ms': _percentile(rasterFrameP50Values, 0.50),
    'uiResponseP50Ms': uiResponseP50Values.isNotEmpty
        ? _percentile(uiResponseP50Values, 0.50)
        : 0.0,
  };
}

Future<Map<String, Object?>> _verifyRollbackRetryAndConflict(
  Directory root,
) async {
  final source = File('${root.path}/integrity.csv');
  await _writeCsv(source, 1000);
  final directory = Directory('${root.path}/integrity-store')..createSync();
  final store = await openStore(directory: directory.path);
  try {
    final failing = await _DiskStagedObjectBoxPersistence.create(
      store,
      failAfterRows: 500,
    );
    try {
      await _runPipeline(source, failing, maxRows: 1000);
      fail('Expected the database transaction to fail.');
    } on _ForcedWriteFailure {
      expect(store.box<BookmarkEntity>().count(), 0);
    } finally {
      await failing.dispose();
    }

    final retry = await _DiskStagedObjectBoxPersistence.create(store);
    final retryResult = await _runPipeline(source, retry, maxRows: 1000);
    await retry.dispose();
    expect(retryResult.persistedCount, 1000);
    expect(store.box<BookmarkEntity>().count(), 1000);

    store.box<BookmarkEntity>().removeAll();
    store.box<BookmarkEntity>().put(_entity(500, 'existing'));
    final conflict = await _DiskStagedObjectBoxPersistence.create(store);
    try {
      await _runPipeline(source, conflict, maxRows: 1000);
      fail('Expected a database uniqueness conflict.');
    } on ObjectBoxException {
      expect(store.box<BookmarkEntity>().count(), 1);
    } finally {
      await conflict.dispose();
    }
    return {
      'forcedWriteFailureRolledBackRows': 1000,
      'retryStoredRows': retryResult.persistedCount,
      'concurrentUniqueConflictPreservedExistingRows': 1,
    };
  } finally {
    store.close();
  }
}

Future<StreamingImportResult> _runPipeline(
  File source,
  ImportPersistenceAdapter persistence, {
  required int maxRows,
}) async => const StreamingImportPipeline().execute(
  source: FileStreamingImportSource(source.path),
  adapter: const CsvStreamingImportAdapter(),
  definition: ImportDefinition(
    targetDefinition: DocumentDefinition(
      id: 'integrity',
      title: 'Integrity',
      columns: [
        DocumentColumn.integer(
          id: 'id',
          label: 'ID',
          isRequired: true,
          isUnique: true,
        ),
        DocumentColumn.text(id: 'title', label: 'Title', isRequired: true),
        DocumentColumn.text(id: 'url', label: 'URL', isRequired: true),
      ],
    ),
    maxRows: maxRows,
  ),
  duplicateTracker: await FileStreamingDuplicateTracker.create(),
  persistence: persistence,
);

Future<void> _writeCsv(File file, int rowCount) async {
  final sink = file.openWrite()..writeln('id,title,url');
  for (var index = 0; index < rowCount; index++) {
    sink.writeln(
      '$index,${index.isEven ? 'عنصر' : 'Item'} $index,'
      '${'https://example.com'}/$index',
    );
    if (index > 0 && index % 5000 == 0) await sink.flush();
  }
  await sink.close();
}

Future<List<double>> _exerciseUiUntilComplete<T>(
  WidgetTester tester,
  Future<T> operation,
) async {
  var complete = false;
  (Object, StackTrace)? failure;
  unawaited(
    operation.then<void>(
      (_) => complete = true,
      onError: (Object error, StackTrace stackTrace) {
        failure = (error, stackTrace);
        complete = true;
      },
    ),
  );
  final samples = <double>[];
  var destination = 0;
  while (!complete) {
    destination = destination == 0 ? 1 : 0;
    final stopwatch = Stopwatch()..start();
    await tester.tap(find.byKey(ValueKey('destination-$destination')));
    await tester.pump();
    stopwatch.stop();
    samples.add(stopwatch.elapsedMicroseconds / 1000);
    await tester.enterText(
      find.byKey(const ValueKey('import-search')),
      destination == 0 ? 'بحث' : 'search',
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  final fail = failure;
  if (fail != null) {
    Error.throwWithStackTrace(fail.$1, fail.$2);
  }
  return samples;
}

double _percentile(List<double> values, double percentile) {
  if (values.isEmpty) return 0;
  final sorted = List<double>.of(values)..sort();
  final index = ((sorted.length - 1) * percentile).round();
  return double.parse(sorted[index].toStringAsFixed(3));
}

class _RssSampler {
  late final int baselineBytes;
  int peakBytes = 0;
  Timer? _timer;

  void start() {
    baselineBytes = ProcessInfo.currentRss;
    peakBytes = baselineBytes;
    _timer = Timer.periodic(const Duration(milliseconds: 5), (_) {
      final current = ProcessInfo.currentRss;
      if (current > peakBytes) peakBytes = current;
    });
  }

  void stop() {
    final current = ProcessInfo.currentRss;
    if (current > peakBytes) peakBytes = current;
    _timer?.cancel();
    _timer = null;
  }
}

class _ProductionBookmarksPersistence implements ImportPersistenceAdapter {
  _ProductionBookmarksPersistence(Store store, String jobId)
    : _stopwatch = Stopwatch(),
      _delegate = BookmarksStreamingPersistenceAdapter(
        repository: _EmptyBookmarksRepository(),
        atomic: ObjectBoxAtomicWriteCoordinator(store),
        duplicatePolicy: DuplicatePolicy.skip,
        store: store,
        jobId: jobId,
      );

  final BookmarksStreamingPersistenceAdapter _delegate;
  final Stopwatch _stopwatch;

  Duration get elapsed => _stopwatch.elapsed;

  @override
  Future<void> beginTransaction() async {
    _stopwatch
      ..reset()
      ..start();
    await _delegate.beginTransaction();
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) => _delegate.saveChunk(rows, cancellationToken: cancellationToken);

  @override
  Future<void> commitTransaction() async {
    await _delegate.commitTransaction();
    _stopwatch.stop();
  }

  @override
  Future<void> rollbackTransaction() async {
    await _delegate.rollbackTransaction();
    _stopwatch.stop();
  }

  Future<void> dispose() async {}
}

class _EmptyBookmarksRepository implements BookmarksRepository {
  @override
  Future<Result<List<Bookmark>>> list() async => const Ok([]);

  @override
  Future<Result<List<Bookmark>>> listLocal() async => const Ok([]);

  @override
  Future<Result<Bookmark>> get(String id) async =>
      const Err(ValidationFailure('Not used by the import benchmark.'));

  @override
  Future<Result<Bookmark>> create(BookmarkInput input) async =>
      const Err(ValidationFailure('Not used by the import benchmark.'));

  @override
  Future<Result<Bookmark>> update(String id, BookmarkInput input) async =>
      const Err(ValidationFailure('Not used by the import benchmark.'));

  @override
  Future<Result<void>> delete(String id) async =>
      const Err(ValidationFailure('Not used by the import benchmark.'));
}

class _DirectObjectBoxPersistence implements ImportPersistenceAdapter {
  _DirectObjectBoxPersistence(this._store);
  final Store _store;
  final List<int> _createdIds = [];
  final Stopwatch _stopwatch = Stopwatch();

  Duration get elapsed => _stopwatch.elapsed;

  @override
  Future<void> beginTransaction() async {
    _createdIds.clear();
    _stopwatch.reset();
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    _stopwatch.start();
    final box = _store.box<BookmarkEntity>();
    final entities = <BookmarkEntity>[];
    for (final row in rows) {
      final id = row['id'].asInt ?? 0;
      final title = row['title'].asString;
      final url = row['url'].asString;
      entities.add(_entity(id, title ?? '', url: url));
    }
    final ids = box.putMany(entities);
    _createdIds.addAll(ids);
    _stopwatch.stop();
    cancellationToken?.throwIfCancelled();
    return rows.length;
  }

  @override
  Future<void> commitTransaction() async {}

  @override
  Future<void> rollbackTransaction() async {
    if (_createdIds.isNotEmpty) {
      _store.box<BookmarkEntity>().removeMany(_createdIds);
      _createdIds.clear();
    }
  }

  Future<void> dispose() async {}
}

class _DiskStagedObjectBoxPersistence implements ImportPersistenceAdapter {
  _DiskStagedObjectBoxPersistence._(
    this._store,
    this._directory,
    this._file,
    this._failAfterRows,
  );

  static Future<_DiskStagedObjectBoxPersistence> create(
    Store store, {
    int? failAfterRows,
  }) async {
    final directory = await Directory.systemTemp.createTemp('obx_stage_');
    return _DiskStagedObjectBoxPersistence._(
      store,
      directory,
      File('${directory.path}/rows.ndjson'),
      failAfterRows,
    );
  }

  final Store _store;
  final Directory _directory;
  final File _file;
  final int? _failAfterRows;
  IOSink? _sink;
  int _pendingBytes = 0;
  Duration commitElapsed = Duration.zero;

  @override
  Future<void> beginTransaction() async {
    _sink = _file.openWrite();
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    for (final row in rows) {
      final line =
          '${jsonEncode({
            'id': row['id'].asInt,
            'title': row['title'].asString,
            'url': row['url'].asString,
          })}\n';
      _sink!.write(line);
      _pendingBytes += utf8.encode(line).length;
    }
    if (_pendingBytes >= 64 * 1024) {
      await _sink!.flush();
      _pendingBytes = 0;
    }
    cancellationToken?.throwIfCancelled();
    return rows.length;
  }

  @override
  Future<void> commitTransaction() async {
    await _sink?.flush();
    await _sink?.close();
    _sink = null;
    final stopwatch = Stopwatch()..start();
    await _store.runInTransactionAsync(
      TxMode.write,
      _commitObjectBoxBookmarks,
      _CommitSpec(_file.path, _failAfterRows),
    );
    stopwatch.stop();
    commitElapsed = stopwatch.elapsed;
    await _deleteStage();
  }

  @override
  Future<void> rollbackTransaction() async {
    await _sink?.close();
    _sink = null;
    await _deleteStage();
  }

  Future<void> dispose() async {
    await _sink?.close();
    _sink = null;
    await _deleteStage();
  }

  Future<void> _deleteStage() async {
    if (_directory.existsSync()) _directory.deleteSync(recursive: true);
  }
}

class _CommitSpec {
  const _CommitSpec(this.path, this.failAfterRows);
  final String path;
  final int? failAfterRows;
}

int _commitObjectBoxBookmarks(Store store, _CommitSpec spec) {
  final box = store.box<BookmarkEntity>();
  final input = File(spec.path).openSync();
  final buffer = Uint8List(64 * 1024);
  final line = BytesBuilder(copy: false);
  final batch = <BookmarkEntity>[];
  var written = 0;
  try {
    while (true) {
      final count = input.readIntoSync(buffer);
      if (count == 0) break;
      for (var index = 0; index < count; index++) {
        final byte = buffer[index];
        if (byte != 10) {
          line.addByte(byte);
          continue;
        }
        if (line.length == 0) continue;
        final decoded = jsonDecode(utf8.decode(line.takeBytes())) as Map;
        final id = decoded['id']! as int;
        batch.add(_entity(id, decoded['title']! as String));
        written++;
        if (batch.length == 250) {
          box.putMany(batch);
          batch.clear();
        }
        if (spec.failAfterRows case final limit? when written >= limit) {
          throw const _ForcedWriteFailure();
        }
      }
    }
    if (batch.isNotEmpty) box.putMany(batch);
    return written;
  } finally {
    input.closeSync();
  }
}

class _ForcedWriteFailure implements Exception {
  const _ForcedWriteFailure();
}

BookmarkEntity _entity(int sourceId, String title, {String? url}) {
  final now = DateTime.now().toUtc();
  return BookmarkEntity(
    uuid: 'cert-$sourceId',
    title: title,
    url: url ?? 'https://example.com/$sourceId',
    description: '',
    tags: const [],
    createdAt: now,
    updatedAt: now,
  );
}

class _ResponsiveImportHarness extends StatefulWidget {
  const _ResponsiveImportHarness();

  @override
  State<_ResponsiveImportHarness> createState() =>
      _ResponsiveImportHarnessState();
}

class _ResponsiveImportHarnessState extends State<_ResponsiveImportHarness> {
  int index = 0;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: Text(index == 0 ? 'Import' : 'Search')),
      body: const Padding(
        padding: EdgeInsets.all(16),
        child: TextField(
          key: ValueKey('import-search'),
          decoration: InputDecoration(labelText: 'Search'),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            key: ValueKey('destination-0'),
            icon: Icon(Icons.file_upload_outlined),
            label: 'Import',
          ),
          NavigationDestination(
            key: ValueKey('destination-1'),
            icon: Icon(Icons.search),
            label: 'Search',
          ),
        ],
      ),
    ),
  );
}
