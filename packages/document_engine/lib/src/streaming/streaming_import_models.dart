import 'package:meta/meta.dart';

import '../import/import_validation.dart';

/// Re-openable byte source used by streaming adapters.
abstract interface class StreamingImportSource {
  /// Encoded size when known without reading the source.
  int? get byteLength;

  /// Optional native path for formats whose libraries require file access.
  String? get filePath;

  /// Opens a fresh, single-subscription stream for each import attempt.
  Stream<List<int>> openRead();
}

/// Parsed row before schema validation.
@immutable
class RawImportRow {
  const RawImportRow({required this.rowNumber, required this.values});

  final int rowNumber;
  final Map<String, Object?> values;
}

/// Bounded streaming execution settings.
@immutable
class StreamingImportOptions {
  const StreamingImportOptions({
    this.queueCapacity = 8,
    this.persistenceBatchSize = 250,
    this.maxReportedIssues = 100,
    this.useWorkerIsolate = true,
  }) : assert(queueCapacity > 0, 'queueCapacity must be positive.'),
       assert(
         persistenceBatchSize > 0,
         'persistenceBatchSize must be positive.',
       ),
       assert(maxReportedIssues >= 0, 'maxReportedIssues cannot be negative.');

  final int queueCapacity;
  final int persistenceBatchSize;
  final int maxReportedIssues;
  final bool useWorkerIsolate;
}

/// Timings captured around the three non-overlapping import phases.
@immutable
class StreamingImportMetrics {
  const StreamingImportMetrics({
    required this.parseDuration,
    required this.validationDuration,
    required this.persistenceDuration,
    required this.endToEndDuration,
    required this.maxQueuedRows,
    required this.maxPersistenceBatchRows,
  });

  final Duration parseDuration;
  final Duration validationDuration;
  final Duration persistenceDuration;
  final Duration endToEndDuration;
  final int maxQueuedRows;
  final int maxPersistenceBatchRows;
}

/// Summary-only result. It never owns all imported row objects.
@immutable
class StreamingImportResult {
  const StreamingImportResult({
    required this.totalRows,
    required this.validCount,
    required this.invalidCount,
    required this.persistedCount,
    required this.duplicateCount,
    required this.issues,
    required this.metrics,
    required this.committed,
    this.unmappedColumns = const [],
  });

  final int totalRows;
  final int validCount;
  final int invalidCount;
  final int persistedCount;
  final int duplicateCount;
  final List<CellValidationIssue> issues;
  final StreamingImportMetrics metrics;
  final bool committed;

  /// Source headers that did not resolve to an importable target column.
  final List<String> unmappedColumns;
}
