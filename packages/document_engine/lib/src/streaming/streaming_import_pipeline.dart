import 'dart:async';

import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../import/import_persistence_adapter.dart';
import '../import/import_validation.dart';
import '../model/document_row.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'bounded_async_queue.dart';
import 'streaming_import_adapter.dart';
import 'streaming_import_models.dart';
import 'streaming_import_staging.dart';
import 'streaming_import_worker_stub.dart'
    if (dart.library.io) 'streaming_import_worker.dart';
import 'streaming_row_validator.dart';

/// Connects parsing, validation, and transactional persistence with bounded
/// hand-off. No phase accumulates every imported row in Dart memory.
class StreamingImportPipeline {
  const StreamingImportPipeline();

  Future<StreamingImportResult> execute({
    required StreamingImportSource source,
    required StreamingImportAdapter adapter,
    required ImportDefinition definition,
    required StreamingDuplicateTracker duplicateTracker,
    required ImportPersistenceAdapter persistence,
    StreamingImportOptions options = const StreamingImportOptions(),
    StreamingDuplicateKeyNormalizer? duplicateKeyNormalizer,
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    final endToEnd = Stopwatch()..start();
    final parseWatch = Stopwatch();
    final validationWatch = Stopwatch();
    final persistenceWatch = Stopwatch();
    final issues = <CellValidationIssue>[];
    var totalRows = 0;
    var validCount = 0;
    var invalidCount = 0;
    var duplicateCount = 0;
    var persistedCount = 0;
    var maxBatch = 0;
    var maxQueueDepth = 0;
    var transactionOpen = false;
    var batch = <DocumentRow>[];
    var unmappedColumns = const <String>[];

    try {
      if (!adapter.isFullyStreaming) {
        throw const DocumentValidationFailure(
          'Adapter does not provide a fully streaming parse path.',
        );
      }
      final byteLength = source.byteLength;
      if (byteLength != null) definition.validateFileSize(byteLength);

      final filePath = source.filePath;
      if (options.useWorkerIsolate &&
          filePath != null &&
          duplicateKeyNormalizer == null &&
          (adapter.formatId == 'csv' ||
              adapter.formatId == 'tsv' ||
              adapter.formatId == 'json')) {
        return await StreamingImportWorker.execute(
          filePath: filePath,
          format: adapter.formatId,
          definition: definition,
          persistence: persistence,
          options: options,
          cancellationToken: cancellationToken,
          onProgress: onProgress,
        );
      }

      final queue = BoundedAsyncQueue<RawImportRow>(options.queueCapacity);
      final rows = StreamIterator(
        adapter.parseRows(
          source,
          definition,
          cancellationToken: cancellationToken,
        ),
      );
      final producer = () async {
        try {
          while (true) {
            cancellationToken?.throwIfCancelled();
            parseWatch.start();
            final hasRow = await rows.moveNext();
            parseWatch.stop();
            if (!hasRow) break;
            await queue.add(rows.current);
          }
          queue.close();
        } on Object catch (error, stackTrace) {
          parseWatch.stop();
          queue.closeWithError(error, stackTrace);
        } finally {
          await rows.cancel();
        }
      }();

      final validator = StreamingRowValidator(
        definition: definition,
        duplicateTracker: duplicateTracker,
        duplicateKeyNormalizer: duplicateKeyNormalizer,
      );
      try {
        while (true) {
          cancellationToken?.throwIfCancelled();
          final rawRow = await queue.take();
          if (rawRow == null) break;
          totalRows++;
          final maxRows = definition.maxRows;
          if (maxRows != null && totalRows > maxRows) {
            throw DocumentValidationFailure(
              'Document contains more than $maxRows rows.',
            );
          }

          if (totalRows % 500 == 0) {
            onProgress?.call(
              DocumentProgress(
                phase: DocumentPhase.validating,
                current: totalRows,
                total: definition.maxRows,
                message: 'Processed $totalRows rows',
              ),
            );
          }

          validationWatch.start();
          final result = validator.validate(rawRow);
          unmappedColumns = validator.unmappedColumns;
          validationWatch.stop();
          if (!result.isValid) {
            invalidCount++;
            if (result.isDuplicate) duplicateCount++;
            final remaining = options.maxReportedIssues - issues.length;
            if (remaining > 0) {
              issues.addAll(result.issues.take(remaining));
            }
            continue;
          }

          validCount++;
          batch.add(result.row!);
          if (batch.length == options.persistenceBatchSize) {
            if (!transactionOpen) {
              persistenceWatch.start();
              transactionOpen = true;
              await persistence.beginTransaction();
              persistenceWatch.stop();
            }
            persistenceWatch.start();
            persistedCount += await _saveBatch(
              persistence,
              batch,
              cancellationToken,
            );
            persistenceWatch.stop();
            if (batch.length > maxBatch) maxBatch = batch.length;
            batch = <DocumentRow>[];
          }
        }
      } finally {
        validationWatch.stop();
        if (!queue.isClosed) queue.close();
        await producer;
        maxQueueDepth = queue.maxDepth;
      }

      final canCommit =
          validCount > 0 && (definition.allowPartial || invalidCount == 0);
      if (!canCommit) {
        if (transactionOpen) {
          persistenceWatch.start();
          await persistence.rollbackTransaction();
          persistenceWatch.stop();
          transactionOpen = false;
        }
        endToEnd.stop();
        return _result(
          totalRows: totalRows,
          validCount: validCount,
          invalidCount: invalidCount,
          persistedCount: 0,
          duplicateCount: duplicateCount,
          issues: issues,
          unmappedColumns: unmappedColumns,
          parseWatch: parseWatch,
          validationWatch: validationWatch,
          persistenceWatch: persistenceWatch,
          endToEnd: endToEnd,
          maxQueueDepth: maxQueueDepth,
          maxBatch: maxBatch,
          committed: false,
        );
      }

      if (!transactionOpen) {
        persistenceWatch.start();
        transactionOpen = true;
        await persistence.beginTransaction();
        persistenceWatch.stop();
      }
      if (batch.isNotEmpty) {
        persistenceWatch.start();
        persistedCount += await _saveBatch(
          persistence,
          batch,
          cancellationToken,
        );
        persistenceWatch.stop();
        if (batch.length > maxBatch) maxBatch = batch.length;
      }
      cancellationToken?.throwIfCancelled();
      persistenceWatch.start();
      await persistence.commitTransaction();
      persistenceWatch.stop();
      transactionOpen = false;
      endToEnd.stop();

      return _result(
        totalRows: totalRows,
        validCount: validCount,
        invalidCount: invalidCount,
        persistedCount: persistedCount,
        duplicateCount: duplicateCount,
        issues: issues,
        unmappedColumns: unmappedColumns,
        parseWatch: parseWatch,
        validationWatch: validationWatch,
        persistenceWatch: persistenceWatch,
        endToEnd: endToEnd,
        maxQueueDepth: maxQueueDepth,
        maxBatch: maxBatch,
        committed: true,
      );
    } on Object catch (error) {
      if (transactionOpen) {
        try {
          await persistence.rollbackTransaction();
        } on Object catch (rollbackError) {
          throw DocumentPersistenceFailure(
            'Import failed ($error) and rollback was incomplete '
            '($rollbackError).',
            rolledBack: false,
            cause: rollbackError,
          );
        }
      }
      rethrow;
    } finally {
      parseWatch.stop();
      validationWatch.stop();
      persistenceWatch.stop();
      endToEnd.stop();
      await duplicateTracker.close();
    }
  }

  StreamingImportResult _result({
    required int totalRows,
    required int validCount,
    required int invalidCount,
    required int persistedCount,
    required int duplicateCount,
    required List<CellValidationIssue> issues,
    required List<String> unmappedColumns,
    required Stopwatch parseWatch,
    required Stopwatch validationWatch,
    required Stopwatch persistenceWatch,
    required Stopwatch endToEnd,
    required int maxQueueDepth,
    required int maxBatch,
    required bool committed,
  }) => StreamingImportResult(
    totalRows: totalRows,
    validCount: validCount,
    invalidCount: invalidCount,
    persistedCount: persistedCount,
    duplicateCount: duplicateCount,
    issues: List.unmodifiable(issues),
    metrics: StreamingImportMetrics(
      parseDuration: parseWatch.elapsed,
      validationDuration: validationWatch.elapsed,
      persistenceDuration: persistenceWatch.elapsed,
      endToEndDuration: endToEnd.elapsed,
      maxQueuedRows: maxQueueDepth,
      maxPersistenceBatchRows: maxBatch,
    ),
    committed: committed,
    unmappedColumns: List.unmodifiable(unmappedColumns),
  );

  Future<int> _saveBatch(
    ImportPersistenceAdapter persistence,
    List<DocumentRow> batch,
    CancellationToken? cancellationToken,
  ) async {
    final saved = await persistence.saveChunk(
      batch,
      cancellationToken: cancellationToken,
    );
    if (saved != batch.length) {
      throw DocumentPersistenceFailure(
        'Persistence adapter saved $saved of ${batch.length} rows.',
      );
    }
    return saved;
  }
}
