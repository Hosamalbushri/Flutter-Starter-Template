import 'package:meta/meta.dart';

import '../import/import_plan.dart';
import '../import/import_report.dart';
import '../progress/document_progress.dart';

/// Execution lifecycle states for an import job.
enum ImportJobStatus {
  /// Job created, awaiting execution.
  pending,

  /// File is being parsed, decoded, and validated against target schema.
  validating,

  /// Validated rows are being transactionally committed to database.
  running,

  /// Import finished successfully (fully or partially according to policy).
  completed,

  /// Import failed due to validation errors or unexpected persistence failure.
  failed,

  /// Import was cancelled cooperatively by the user.
  cancelled,
}

/// Represents an independent, asynchronous import job managed by the import engine.
@immutable
class ImportJob {
  const ImportJob({
    required this.id,
    required this.datasetId,
    required this.datasetLabel,
    required this.fileName,
    required this.fileSizeBytes,
    required this.format,
    required this.createdAt,
    this.status = ImportJobStatus.pending,
    this.duplicatePolicy = DuplicatePolicy.skip,
    this.columnMappings = const {},
    this.progress,
    this.plan,
    this.report,
    this.totalRows = 0,
    this.processedCount = 0,
    this.validCount = 0,
    this.invalidCount = 0,
    this.importedCount = 0,
    this.duplicateCount = 0,
    this.skippedCount = 0,
    this.failedCount = 0,
    this.errors = const [],
    this.warnings = const [],
    this.createdIds = const [],
    this.updatedIds = const [],
    this.skippedIds = const [],
    this.unmappedColumns = const [],
    this.startedAt,
    this.completedAt,
    this.failureReason,
  });

  /// Unique identifier of this job.
  final String id;

  /// Target dataset identifier (e.g. 'bookmarks', 'collections', 'sales_target').
  final String datasetId;

  /// Human-readable label for target dataset.
  final String datasetLabel;

  /// Original file name picked by the user.
  final String fileName;

  /// File size in bytes.
  final int fileSizeBytes;

  /// File format extension ('csv', 'xlsx', 'json').
  final String format;

  /// Current execution state.
  final ImportJobStatus status;

  /// Duplicate resolution policy.
  final DuplicatePolicy duplicatePolicy;

  /// Source file header to target column mappings.
  final Map<String, String> columnMappings;

  /// Detailed progress snapshot.
  final DocumentProgress? progress;

  /// Pre-commit validation plan.
  final ImportPlan? plan;

  /// Final post-execution report.
  final ImportResultReport? report;

  final int totalRows;
  final int processedCount;
  final int validCount;
  final int invalidCount;
  final int importedCount;
  final int duplicateCount;
  final int skippedCount;
  final int failedCount;

  final List<String> errors;
  final List<String> warnings;
  final List<String> createdIds;
  final List<String> updatedIds;
  final List<String> skippedIds;
  final List<String> unmappedColumns;

  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? failureReason;

  /// Whether the job is actively executing (validating or writing).
  bool get isActive =>
      status == ImportJobStatus.pending ||
      status == ImportJobStatus.validating ||
      status == ImportJobStatus.running;

  /// Whether the job has terminated (completed, failed, or cancelled).
  bool get isFinished =>
      status == ImportJobStatus.completed ||
      status == ImportJobStatus.failed ||
      status == ImportJobStatus.cancelled;

  /// Normalized progress percentage [0.0 - 1.0].
  double get progressFraction {
    if (status == ImportJobStatus.completed) return 1;
    if (progress?.fraction != null) return progress!.fraction!;
    if (totalRows > 0 && processedCount > 0) {
      return (processedCount / totalRows).clamp(0, 1);
    }
    return 0;
  }

  /// Copies this job with updated attributes.
  ImportJob copyWith({
    ImportJobStatus? status,
    DuplicatePolicy? duplicatePolicy,
    Map<String, String>? columnMappings,
    DocumentProgress? progress,
    ImportPlan? plan,
    ImportResultReport? report,
    int? totalRows,
    int? processedCount,
    int? validCount,
    int? invalidCount,
    int? importedCount,
    int? duplicateCount,
    int? skippedCount,
    int? failedCount,
    List<String>? errors,
    List<String>? warnings,
    List<String>? createdIds,
    List<String>? updatedIds,
    List<String>? skippedIds,
    List<String>? unmappedColumns,
    DateTime? startedAt,
    DateTime? completedAt,
    String? failureReason,
    bool clearProgress = false,
    bool clearPlan = false,
    bool clearFailureReason = false,
  }) => ImportJob(
    id: id,
    datasetId: datasetId,
    datasetLabel: datasetLabel,
    fileName: fileName,
    fileSizeBytes: fileSizeBytes,
    format: format,
    createdAt: createdAt,
    status: status ?? this.status,
    duplicatePolicy: duplicatePolicy ?? this.duplicatePolicy,
    columnMappings: columnMappings ?? this.columnMappings,
    progress: clearProgress ? null : (progress ?? this.progress),
    plan: clearPlan ? null : (plan ?? this.plan),
    report: report ?? this.report,
    totalRows: totalRows ?? this.totalRows,
    processedCount: processedCount ?? this.processedCount,
    validCount: validCount ?? this.validCount,
    invalidCount: invalidCount ?? this.invalidCount,
    importedCount: importedCount ?? this.importedCount,
    duplicateCount: duplicateCount ?? this.duplicateCount,
    skippedCount: skippedCount ?? this.skippedCount,
    failedCount: failedCount ?? this.failedCount,
    errors: errors ?? this.errors,
    warnings: warnings ?? this.warnings,
    createdIds: createdIds ?? this.createdIds,
    updatedIds: updatedIds ?? this.updatedIds,
    skippedIds: skippedIds ?? this.skippedIds,
    unmappedColumns: unmappedColumns ?? this.unmappedColumns,
    startedAt: startedAt ?? this.startedAt,
    completedAt: completedAt ?? this.completedAt,
    failureReason: clearFailureReason
        ? null
        : (failureReason ?? this.failureReason),
  );
}
