import 'dart:async';

import '../failure/document_failure.dart';
import '../import/document_import_delegate.dart';
import '../import/import_definition.dart';
import '../import/import_plan.dart';
import '../import/import_report.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import '../registry/document_format_registry.dart';
import '../streaming/streaming_import_models.dart';
import 'import_job.dart';

/// Central, non-blocking manager coordinating import jobs independently of
/// widget trees or UI lifecycles.
class ImportJobManager {
  ImportJobManager({DocumentFormatRegistry? registry})
    : registry = registry ?? DocumentFormatRegistry.standard();

  /// Default application-wide singleton instance.
  static final ImportJobManager instance = ImportJobManager();

  final DocumentFormatRegistry registry;

  final Map<String, ImportJob> _jobs = {};
  final Map<String, List<int>> _jobPayloads = {};
  final Map<String, CancellationToken> _tokens = {};
  final Map<String, Future<StreamingImportResult> Function(CancellationToken)>
  _streamingExecutors = {};
  int _nextJobSequence = 0;

  final StreamController<ImportJob> _jobUpdates =
      StreamController<ImportJob>.broadcast();
  final StreamController<List<ImportJob>> _allJobs =
      StreamController<List<ImportJob>>.broadcast();

  /// Stream of individual job state changes.
  Stream<ImportJob> get jobUpdates => _jobUpdates.stream;

  /// Stream emitting full snapshot of all tracked jobs whenever a job changes.
  Stream<List<ImportJob>> get allJobsStream => _allJobs.stream;

  /// Returns unmodifiable list of all known jobs sorted newest first.
  List<ImportJob> get allJobs {
    final list = _jobs.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(list);
  }

  /// Returns active (pending, validating, or running) jobs.
  List<ImportJob> get activeJobs =>
      allJobs.where((j) => j.isActive).toList(growable: false);

  /// Returns finished (completed, failed, or cancelled) jobs.
  List<ImportJob> get completedJobs =>
      allJobs.where((j) => j.isFinished).toList(growable: false);

  /// Retrieves a specific job by [jobId].
  ImportJob? getJob(String jobId) => _jobs[jobId];

  /// Bytes still retained for jobs that have not reached a reusable plan.
  /// Exposed for diagnostics and memory certification.
  int get retainedPayloadBytes => _jobPayloads.values.fold(
    0,
    (total, payload) => total + payload.length,
  );

  /// Validated rows retained to support pending, failed, or cancelled retries.
  /// Completed jobs must not contribute to this value.
  int get retainedPlanRows => _jobs.values.fold(
    0,
    (total, job) => total + (job.plan?.validCount ?? 0),
  );

  /// Creates and registers a new pending [ImportJob].
  ImportJob createJob({
    required String datasetId,
    required String datasetLabel,
    required String fileName,
    required List<int> bytes,
    required String format,
    DuplicatePolicy duplicatePolicy = DuplicatePolicy.skip,
    Map<String, String> columnMappings = const {},
  }) {
    final cleanFormat = format.toLowerCase().replaceFirst('.', '');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final jobId =
        'job_${datasetId}_${timestamp}_${bytes.length}_${_nextJobSequence++}';

    final job = ImportJob(
      id: jobId,
      datasetId: datasetId,
      datasetLabel: datasetLabel,
      fileName: fileName,
      fileSizeBytes: bytes.length,
      format: cleanFormat,
      createdAt: DateTime.now(),
      duplicatePolicy: duplicatePolicy,
      columnMappings: columnMappings,
    );

    _jobs[jobId] = job;
    _jobPayloads[jobId] = bytes;
    _emitUpdate(job);
    return job;
  }

  /// Registers a path/stream-backed job without retaining the file bytes.
  ///
  /// The caller owns the source lifetime and supplies a fresh pipeline runner
  /// to [startStreamingJob], including for retries.
  ImportJob createStreamingJob({
    required String datasetId,
    required String datasetLabel,
    required String fileName,
    required int fileSizeBytes,
    required String format,
    DuplicatePolicy duplicatePolicy = DuplicatePolicy.skip,
    Map<String, String> columnMappings = const {},
  }) {
    final cleanFormat = format.toLowerCase().replaceFirst('.', '');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final jobId =
        'stream_job_${datasetId}_${timestamp}_${fileSizeBytes}_${_nextJobSequence++}';
    final job = ImportJob(
      id: jobId,
      datasetId: datasetId,
      datasetLabel: datasetLabel,
      fileName: fileName,
      fileSizeBytes: fileSizeBytes,
      format: cleanFormat,
      createdAt: DateTime.now(),
      duplicatePolicy: duplicatePolicy,
      columnMappings: columnMappings,
    );
    _jobs[jobId] = job;
    _emitUpdate(job);
    return job;
  }

  /// Updates live progress for an active job.
  void updateJobProgress(String jobId, DocumentProgress progress) {
    final existing = _jobs[jobId];
    if (existing == null || !existing.isActive) return;
    final updated = existing.copyWith(
      progress: progress,
      totalRows: progress.total ?? existing.totalRows,
      processedCount: progress.current,
    );
    _jobs[jobId] = updated;
    _emitUpdate(updated);
  }

  /// Runs the additive streaming pipeline while preserving the existing job
  /// lifecycle and operation-center streams.
  Future<ImportJob> startStreamingJob(
    String jobId, {
    required Future<StreamingImportResult> Function(
      CancellationToken cancellationToken,
    )
    execute,
  }) async {
    final existing = _jobs[jobId];
    if (existing == null) {
      throw const DocumentValidationFailure('Job not found.');
    }
    _streamingExecutors[jobId] = execute;
    _tokens[jobId]?.cancel();
    final token = CancellationToken();
    _tokens[jobId] = token;
    final running = existing.copyWith(
      status: ImportJobStatus.running,
      startedAt: existing.startedAt ?? DateTime.now(),
      progress: const DocumentProgress(
        phase: DocumentPhase.parsing,
        current: 0,
        message: 'Streaming import in progress...',
      ),
    );
    _jobs[jobId] = running;
    _emitUpdate(running);

    try {
      final result = await execute(token);
      if (!result.committed) {
        final failed = running.copyWith(
          status: ImportJobStatus.failed,
          completedAt: DateTime.now(),
          totalRows: result.totalRows,
          validCount: result.validCount,
          invalidCount: result.invalidCount,
          duplicateCount: result.duplicateCount,
          unmappedColumns: result.unmappedColumns,
          warnings: _unmappedWarnings(result.unmappedColumns),
          errors: result.issues.map((issue) => issue.message).toList(),
          failureReason:
              'Streaming validation did not produce a committable import.',
          clearProgress: true,
        );
        _jobs[jobId] = failed;
        _emitUpdate(failed);
        return failed;
      }
      final report = ImportResultReport(
        totalRead: result.totalRows,
        validCount: result.validCount,
        invalidCount: result.invalidCount,
        duplicateCount: result.duplicateCount,
        importedCount: result.persistedCount,
        failedCount: result.invalidCount,
        errors: result.issues.map((issue) => issue.message).toList(),
        warnings: _unmappedWarnings(result.unmappedColumns),
      );
      final completed = running.copyWith(
        status: ImportJobStatus.completed,
        report: report,
        completedAt: DateTime.now(),
        totalRows: result.totalRows,
        processedCount: result.totalRows,
        validCount: result.validCount,
        invalidCount: result.invalidCount,
        importedCount: result.persistedCount,
        duplicateCount: result.duplicateCount,
        unmappedColumns: result.unmappedColumns,
        warnings: _unmappedWarnings(result.unmappedColumns),
        failedCount: result.invalidCount,
        clearProgress: true,
        clearPlan: true,
      );
      _jobs[jobId] = completed;
      _streamingExecutors.remove(jobId);
      _emitUpdate(completed);
      return completed;
    } on DocumentCancellationFailure {
      final cancelled = running.copyWith(
        status: ImportJobStatus.cancelled,
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = cancelled;
      _emitUpdate(cancelled);
      return cancelled;
    } on Exception catch (error) {
      final failed = running.copyWith(
        status: ImportJobStatus.failed,
        completedAt: DateTime.now(),
        failureReason: error.toString(),
        clearProgress: true,
      );
      _jobs[jobId] = failed;
      _emitUpdate(failed);
      return failed;
    } finally {
      if (identical(_tokens[jobId], token)) _tokens.remove(jobId);
    }
  }

  /// Retries a path-backed streaming job using its original re-openable source.
  Future<ImportJob> retryStreamingJob(String jobId) async {
    final job = _jobs[jobId];
    final execute = _streamingExecutors[jobId];
    if (job == null || execute == null) {
      throw const DocumentValidationFailure(
        'Streaming job source is no longer available for retry.',
      );
    }
    final reset = job.copyWith(
      status: ImportJobStatus.pending,
      errors: const [],
      warnings: const [],
      clearFailureReason: true,
      clearProgress: true,
    );
    _jobs[jobId] = reset;
    _emitUpdate(reset);
    return startStreamingJob(jobId, execute: execute);
  }

  /// Prepares and validates an [ImportPlan] for the job payload against [definition].
  Future<ImportPlan> preparePlanForJob(
    String jobId, {
    required ImportDefinition definition,
  }) async {
    final job = _jobs[jobId];
    final bytes = _jobPayloads[jobId];
    if (job == null || bytes == null) {
      throw const DocumentValidationFailure('Job or payload not found.');
    }

    _tokens[jobId]?.cancel();
    final token = CancellationToken();
    _tokens[jobId] = token;

    final validatingJob = job.copyWith(
      status: ImportJobStatus.validating,
      startedAt: DateTime.now(),
      progress: const DocumentProgress(
        phase: DocumentPhase.validating,
        current: 0,
        total: 100,
        message: 'Validating dataset...',
      ),
    );
    _jobs[jobId] = validatingJob;
    _emitUpdate(validatingJob);

    try {
      final adapter = registry.getImportAdapter(job.format);
      final mergedDefinition = definition.copyWith(
        columnMappings: {
          ...definition.columnMappings,
          ...job.columnMappings,
        },
      );

      final plan = await adapter.preparePlan(
        bytes,
        mergedDefinition,
        cancellationToken: token,
        onProgress: (progress) {
          if (_tokens[jobId] == token) {
            final updated = _jobs[jobId]?.copyWith(
              progress: progress,
              totalRows: progress.total ?? planSummaryTotal(job),
              processedCount: progress.current,
            );
            if (updated != null) {
              _jobs[jobId] = updated;
              _emitUpdate(updated);
            }
          }
        },
      );

      final updatedJob = (_jobs[jobId] ?? job).copyWith(
        status: ImportJobStatus.pending,
        plan: plan,
        totalRows: plan.totalInspected,
        validCount: plan.validCount,
        invalidCount: plan.invalidCount,
        warnings: [
          ...plan.warnings.map((w) => w.message),
          ..._unmappedWarnings(plan.unmappedColumns),
        ],
        unmappedColumns: plan.unmappedColumns,
        errors: plan.invalidRows
            .expand(
              (r) => r.issues.map((i) => 'Row ${r.rowNumber}: ${i.message}'),
            )
            .toList(),
        clearProgress: true,
      );
      _jobs[jobId] = updatedJob;
      // The validated plan is now the single source of truth. Keeping the
      // encoded file as well would retain two complete representations.
      _jobPayloads.remove(jobId);
      _emitUpdate(updatedJob);
      return plan;
    } on DocumentCancellationFailure {
      final cancelledJob = (_jobs[jobId] ?? job).copyWith(
        status: ImportJobStatus.cancelled,
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = cancelledJob;
      _emitUpdate(cancelledJob);
      rethrow;
    } on Exception catch (e) {
      final failedJob = (_jobs[jobId] ?? job).copyWith(
        status: ImportJobStatus.failed,
        failureReason: e.toString(),
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = failedJob;
      _emitUpdate(failedJob);
      rethrow;
    } finally {
      if (identical(_tokens[jobId], token)) {
        _tokens.remove(jobId);
      }
    }
  }

  /// Executes persistence of the import job asynchronously and non-blockingly.
  ///
  /// Can be awaited by the caller, or triggered as fire-and-forget; in either
  /// case, the job continues executing safely if the calling page unmounts.
  Future<ImportJob> startJob(
    String jobId, {
    required DocumentImportDelegate delegate,
    ImportPlan? precomputedPlan,
  }) async {
    final existingJob = _jobs[jobId];
    if (existingJob == null) {
      throw const DocumentValidationFailure('Job not found.');
    }
    var current = existingJob;

    var plan =
        precomputedPlan ??
        current.plan ??
        const ImportPlan(
          totalInspected: 0,
          validRows: [],
          invalidRows: [],
          warnings: [],
          canCommit: false,
        );

    // If no precomputed plan, generate it now
    if (plan.validRows.isEmpty && plan.totalInspected == 0) {
      if (!_jobPayloads.containsKey(jobId)) {
        throw const DocumentValidationFailure(
          'Job has no retained payload or validated plan.',
        );
      }
      try {
        plan = await preparePlanForJob(
          jobId,
          definition: delegate.importDefinition,
        );
        current = _jobs[jobId] ?? current;
      } on Exception catch (_) {
        return _jobs[jobId] ?? current;
      }
    }

    _tokens[jobId]?.cancel();
    final token = CancellationToken();
    _tokens[jobId] = token;

    if (!plan.canCommit && plan.validRows.isEmpty) {
      final failedJob = current.copyWith(
        status: ImportJobStatus.failed,
        failureReason: 'No valid rows found to commit.',
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = failedJob;
      _emitUpdate(failedJob);
      return failedJob;
    }

    final runningJob = current.copyWith(
      status: ImportJobStatus.running,
      startedAt: current.startedAt ?? DateTime.now(),
      totalRows: plan.validCount,
      progress: DocumentProgress(
        phase: DocumentPhase.committing,
        current: 0,
        total: plan.validCount,
        message: 'Importing ${plan.validCount} records in background...',
      ),
    );
    _jobs[jobId] = runningJob;
    _emitUpdate(runningJob);

    try {
      // Chunked execution with micro-task yields to ensure UI isolate is never starved
      final report = await delegate.executeImport(
        validRows: plan.validRows,
        duplicatePolicy: current.duplicatePolicy,
        cancellationToken: token,
      );
      // A delegate may finish the current database transaction after a cancel
      // request. Do not publish completion until cooperative cancellation has
      // been observed after the in-flight operation has actually returned.
      token.throwIfCancelled();

      final completedJob = (_jobs[jobId] ?? runningJob).copyWith(
        status: ImportJobStatus.completed,
        report: report,
        completedAt: DateTime.now(),
        importedCount: report.importedCount,
        duplicateCount: report.duplicateCount,
        skippedCount: report.skippedCount,
        failedCount: report.failedCount + plan.invalidCount,
        createdIds: report.createdIds,
        updatedIds: report.updatedIds,
        skippedIds: report.skippedIds,
        errors: [
          ...plan.invalidRows.expand(
            (r) => r.issues.map((i) => 'Row ${r.rowNumber}: ${i.message}'),
          ),
          ...report.errors,
        ],
        warnings: [
          ...plan.warnings.map((w) => w.message),
          ..._unmappedWarnings(plan.unmappedColumns),
          ...report.warnings,
        ],
        unmappedColumns: plan.unmappedColumns,
        clearProgress: true,
        clearPlan: true,
      );

      _jobs[jobId] = completedJob;
      _jobPayloads.remove(jobId);
      _emitUpdate(completedJob);
      return completedJob;
    } on DocumentCancellationFailure {
      final cancelledJob = (_jobs[jobId] ?? runningJob).copyWith(
        status: ImportJobStatus.cancelled,
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = cancelledJob;
      _emitUpdate(cancelledJob);
      return cancelledJob;
    } on Exception catch (e) {
      final failedJob = (_jobs[jobId] ?? runningJob).copyWith(
        status: ImportJobStatus.failed,
        failureReason: e.toString(),
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = failedJob;
      _emitUpdate(failedJob);
      return failedJob;
    } finally {
      _tokens.remove(jobId);
    }
  }

  /// Cancels an active job cooperatively.
  void cancelJob(String jobId) {
    final token = _tokens[jobId];
    if (token != null && !token.isCancelled) {
      token.cancel();
    }
    final job = _jobs[jobId];
    // Validation and writes acknowledge cancellation in their own catch
    // blocks. Publishing `cancelled` here would claim completion while work
    // is still in flight. A pending job has no operation to wait for.
    if (job != null && job.status == ImportJobStatus.pending && token == null) {
      final updated = job.copyWith(
        status: ImportJobStatus.cancelled,
        completedAt: DateTime.now(),
        clearProgress: true,
      );
      _jobs[jobId] = updated;
      _emitUpdate(updated);
    }
  }

  /// Retries a failed or cancelled job safely with idempotency.
  Future<ImportJob> retryJob(
    String jobId, {
    required DocumentImportDelegate delegate,
  }) async {
    final job = _jobs[jobId];
    if (job == null) {
      throw const DocumentValidationFailure('Job not found for retry.');
    }

    final resetJob = job.copyWith(
      status: ImportJobStatus.pending,
      errors: const [],
      warnings: const [],
      clearFailureReason: true,
      clearProgress: true,
    );
    _jobs[jobId] = resetJob;
    _emitUpdate(resetJob);

    return startJob(jobId, delegate: delegate, precomputedPlan: job.plan);
  }

  /// Removes completed, failed, or cancelled jobs from memory.
  void clearCompletedJobs() {
    final idsToRemove = _jobs.entries
        .where((e) => e.value.isFinished)
        .map((e) => e.key)
        .toList();
    for (final id in idsToRemove) {
      _jobs.remove(id);
      _jobPayloads.remove(id);
      _tokens.remove(id);
      _streamingExecutors.remove(id);
    }
    _allJobs.add(allJobs);
  }

  void _emitUpdate(ImportJob job) {
    if (!_jobUpdates.isClosed) {
      _jobUpdates.add(job);
    }
    if (!_allJobs.isClosed) {
      _allJobs.add(allJobs);
    }
  }

  int planSummaryTotal(ImportJob job) =>
      job.plan?.totalInspected ?? job.totalRows;

  List<String> _unmappedWarnings(List<String> columns) => columns.isEmpty
      ? const []
      : ['Unmapped columns were ignored: ${columns.join(', ')}'];

  void dispose() {
    for (final token in _tokens.values) {
      token.cancel();
    }
    _jobUpdates.close();
    _allJobs.close();
    _jobs.clear();
    _jobPayloads.clear();
    _tokens.clear();
    _streamingExecutors.clear();
  }
}
