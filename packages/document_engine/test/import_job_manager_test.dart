import 'dart:async';
import 'dart:convert';

import 'package:document_engine/document_engine.dart';
import 'package:test/test.dart';

class _MockImportDelegate implements DocumentImportDelegate {
  _MockImportDelegate({
    required this.datasetId,
    required this.datasetLabel,
    required this.importDefinition,
    this.delayPerRow = Duration.zero,
  });

  @override
  final String datasetId;

  @override
  final String datasetLabel;

  @override
  final ImportDefinition importDefinition;

  final Duration delayPerRow;
  int executeCallCount = 0;

  @override
  Future<ImportResultReport> executeImport({
    required List<DocumentRow> validRows,
    required DuplicatePolicy duplicatePolicy,
    CancellationToken? cancellationToken,
  }) async {
    executeCallCount++;
    final createdIds = <String>[];
    for (var i = 0; i < validRows.length; i++) {
      if (delayPerRow > Duration.zero) {
        await Future<void>.delayed(delayPerRow);
      }
      cancellationToken?.throwIfCancelled();
      createdIds.add('id_$i');
    }
    return ImportResultReport(
      totalRead: validRows.length,
      validCount: validRows.length,
      invalidCount: 0,
      duplicateCount: 0,
      importedCount: validRows.length,
      failedCount: 0,
      createdIds: createdIds,
    );
  }
}

void main() {
  group('ImportJobManager Engine Tests', () {
    late ImportJobManager manager;
    late DocumentDefinition schema;
    late ImportDefinition definition;
    late _MockImportDelegate delegate;

    setUp(() {
      manager = ImportJobManager();
      schema = DocumentDefinition(
        id: 'test_schema',
        title: 'Test Schema',
        columns: [
          DocumentColumn.text(
            id: 'title',
            label: 'Title',
            isRequired: true,
            supportedAliases: const ['عنوان', 'name', 'الاسم'],
          ),
          DocumentColumn.text(
            id: 'url',
            label: 'URL',
            isRequired: true,
            isUnique: true,
            supportedAliases: const ['link', 'الرابط'],
          ),
          DocumentColumn.text(
            id: 'category',
            label: 'Category',
            supportedAliases: const ['المجموعة', 'folder'],
          ),
        ],
      );
      definition = ImportDefinition(targetDefinition: schema);
      delegate = _MockImportDelegate(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        importDefinition: definition,
      );
    });

    tearDown(() {
      manager.dispose();
    });

    test('creates and tracks pending job', () {
      final bytes = utf8.encode('title,url\nTest,https://example.com');
      final job = manager.createJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'items.csv',
        bytes: bytes,
        format: 'csv',
      );

      expect(job.status, ImportJobStatus.pending);
      expect(job.isActive, isTrue);
      expect(manager.getJob(job.id), isNotNull);
      expect(manager.activeJobs, contains(job));
    });

    test('streaming job retains neither payload nor ImportPlan rows', () async {
      final job = manager.createStreamingJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'large.csv',
        fileSizeBytes: 4000000,
        format: 'csv',
      );

      final completed = await manager.startStreamingJob(
        job.id,
        execute: (_) async => const StreamingImportResult(
          totalRows: 100000,
          validCount: 100000,
          invalidCount: 0,
          persistedCount: 100000,
          duplicateCount: 0,
          issues: [],
          metrics: StreamingImportMetrics(
            parseDuration: Duration(seconds: 1),
            validationDuration: Duration(seconds: 1),
            persistenceDuration: Duration(seconds: 1),
            endToEndDuration: Duration(seconds: 3),
            maxQueuedRows: 8,
            maxPersistenceBatchRows: 250,
          ),
          committed: true,
          unmappedColumns: ['legacy_note'],
        ),
      );

      expect(completed.status, ImportJobStatus.completed);
      expect(completed.importedCount, 100000);
      expect(completed.unmappedColumns, ['legacy_note']);
      expect(completed.warnings, contains(contains('legacy_note')));
      expect(completed.report?.warnings, contains(contains('legacy_note')));
      expect(manager.retainedPayloadBytes, 0);
      expect(manager.retainedPlanRows, 0);
    });

    test('streaming job can retry without retaining file bytes', () async {
      final job = manager.createStreamingJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'retry.csv',
        fileSizeBytes: 128,
        format: 'csv',
      );
      var attempts = 0;
      Future<StreamingImportResult> execute(CancellationToken _) async {
        attempts++;
        if (attempts == 1) throw Exception('temporary failure');
        return const StreamingImportResult(
          totalRows: 1,
          validCount: 1,
          invalidCount: 0,
          persistedCount: 1,
          duplicateCount: 0,
          issues: [],
          metrics: StreamingImportMetrics(
            parseDuration: Duration.zero,
            validationDuration: Duration.zero,
            persistenceDuration: Duration.zero,
            endToEndDuration: Duration.zero,
            maxQueuedRows: 1,
            maxPersistenceBatchRows: 1,
          ),
          committed: true,
        );
      }

      final failed = await manager.startStreamingJob(job.id, execute: execute);
      expect(failed.status, ImportJobStatus.failed);
      final retried = await manager.retryStreamingJob(job.id);

      expect(retried.status, ImportJobStatus.completed);
      expect(attempts, 2);
      expect(manager.retainedPayloadBytes, 0);
    });

    test('prepares plan and validates fields with dynamic aliases', () async {
      // Headers written in Arabic
      final bytes = utf8.encode(
        'عنوان,الرابط,المجموعة\nموقع فلاتر,https://flutter.dev,برمجة\n',
      );
      final job = manager.createJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'arabic.csv',
        bytes: bytes,
        format: 'csv',
      );

      final plan = await manager.preparePlanForJob(
        job.id,
        definition: definition,
      );
      expect(plan.validCount, 1);
      expect(plan.invalidCount, 0);
      expect(plan.canCommit, isTrue);

      final updatedJob = manager.getJob(job.id);
      expect(updatedJob?.validCount, 1);
    });

    test('executes import job to completion asynchronously', () async {
      final bytes = utf8.encode(
        'title,url\nItem 1,https://1.com\nItem 2,https://2.com\n',
      );
      final job = manager.createJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'items.csv',
        bytes: bytes,
        format: 'csv',
      );

      final completedJob = await manager.startJob(job.id, delegate: delegate);

      expect(completedJob.status, ImportJobStatus.completed);
      expect(completedJob.importedCount, 2);
      expect(completedJob.isFinished, isTrue);
      expect(manager.completedJobs, contains(completedJob));
      expect(manager.activeJobs, isEmpty);
    });

    test('cancels active job cooperatively within milliseconds', () async {
      final slowDelegate = _MockImportDelegate(
        datasetId: 'slow_items',
        datasetLabel: 'Slow Items',
        importDefinition: definition,
        delayPerRow: const Duration(milliseconds: 20),
      );

      final rows = List.generate(
        100,
        (i) => 'Item $i,https://$i.com',
      ).join('\n');
      final bytes = utf8.encode('title,url\n$rows');
      final job = manager.createJob(
        datasetId: 'slow_items',
        datasetLabel: 'Slow Items',
        fileName: 'slow.csv',
        bytes: bytes,
        format: 'csv',
      );

      final future = manager.startJob(job.id, delegate: slowDelegate);

      // Cancel after 30ms
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final sw = Stopwatch()..start();
      manager.cancelJob(job.id);
      expect(manager.getJob(job.id)?.status, ImportJobStatus.running);
      final finalJob = await future;
      sw.stop();

      expect(finalJob.status, ImportJobStatus.cancelled);
      expect(sw.elapsedMilliseconds, lessThan(300));
      expect(manager.completedJobs, contains(finalJob));

      final retried = await manager.retryJob(job.id, delegate: delegate);
      expect(retried.status, ImportJobStatus.completed);
      expect(retried.importedCount, 100);
    });

    test(
      'waits for an in-flight write before publishing cancellation',
      () async {
        final delegateStarted = Completer<void>();
        final allowDelegateToReturn = Completer<void>();
        final ignoringDelegate = _BlockingImportDelegate(
          importDefinition: definition,
          started: delegateStarted,
          allowReturn: allowDelegateToReturn,
        );
        final bytes = utf8.encode('title,url\nOne,https://one.example');
        final job = manager.createJob(
          datasetId: 'test_items',
          datasetLabel: 'Test Items',
          fileName: 'cancel.csv',
          bytes: bytes,
          format: 'csv',
        );

        final running = manager.startJob(job.id, delegate: ignoringDelegate);
        await delegateStarted.future;
        manager.cancelJob(job.id);

        expect(manager.getJob(job.id)?.status, ImportJobStatus.running);
        allowDelegateToReturn.complete();
        final result = await running;
        expect(result.status, ImportJobStatus.cancelled);
      },
    );

    test('safely retries a cancelled or failed job', () async {
      final bytes = utf8.encode(
        'title,url\nItem A,https://a.com\nItem B,https://b.com',
      );
      final job = manager.createJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'retry.csv',
        bytes: bytes,
        format: 'csv',
      );

      // Cancel immediately
      manager.cancelJob(job.id);
      expect(manager.getJob(job.id)?.status, ImportJobStatus.cancelled);

      // Retry
      final retriedJob = await manager.retryJob(job.id, delegate: delegate);
      expect(retriedJob.status, ImportJobStatus.completed);
      expect(retriedJob.importedCount, 2);
    });

    test('handles 10,000 records smoothly with progress reporting', () async {
      final buffer = StringBuffer('title,url\n');
      for (var i = 0; i < 10000; i++) {
        buffer.writeln('Item $i,https://item$i.com');
      }
      final bytes = utf8.encode(buffer.toString());

      final job = manager.createJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'ten_k.csv',
        bytes: bytes,
        format: 'csv',
      );

      final sw = Stopwatch()..start();
      final completed = await manager.startJob(job.id, delegate: delegate);
      sw.stop();

      expect(completed.status, ImportJobStatus.completed);
      expect(completed.importedCount, 10000);
      expect(sw.elapsedMilliseconds, lessThan(4000));
      expect(manager.retainedPayloadBytes, 0);
      expect(manager.retainedPlanRows, 0);
    });

    test('clears completed jobs from history', () async {
      final bytes = utf8.encode('title,url\nTest,https://test.com');
      final job = manager.createJob(
        datasetId: 'test_items',
        datasetLabel: 'Test Items',
        fileName: 'clear.csv',
        bytes: bytes,
        format: 'csv',
      );

      await manager.startJob(job.id, delegate: delegate);
      expect(manager.completedJobs.length, 1);

      manager.clearCompletedJobs();
      expect(manager.completedJobs, isEmpty);
      expect(manager.getJob(job.id), null);
    });
  });
}

class _BlockingImportDelegate implements DocumentImportDelegate {
  _BlockingImportDelegate({
    required this.importDefinition,
    required this.started,
    required this.allowReturn,
  });

  @override
  String get datasetId => 'test_items';

  @override
  String get datasetLabel => 'Test Items';

  @override
  final ImportDefinition importDefinition;

  final Completer<void> started;
  final Completer<void> allowReturn;

  @override
  Future<ImportResultReport> executeImport({
    required List<DocumentRow> validRows,
    required DuplicatePolicy duplicatePolicy,
    CancellationToken? cancellationToken,
  }) async {
    started.complete();
    await allowReturn.future;
    return ImportResultReport(
      totalRead: validRows.length,
      validCount: validRows.length,
      invalidCount: 0,
      duplicateCount: 0,
      importedCount: validRows.length,
      failedCount: 0,
    );
  }
}
