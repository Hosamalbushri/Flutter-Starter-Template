import 'package:meta/meta.dart';

import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'import_definition.dart';
import 'import_report.dart';

/// Callback executed when the user commits a validated import plan.
typedef UnifiedImportCommitCallback =
    Future<ImportResultReport> Function({
      required List<int>? bytes,
      required String? filePath,
      required String format,
      required DuplicatePolicy duplicatePolicy,
      required CancellationToken cancellationToken,
      required DocumentProgressCallback onProgress,
    });

/// Unified configuration contract provided by any feature package to open the
/// shared full-screen import workflow.
@immutable
class UnifiedImportConfig {
  const UnifiedImportConfig({
    required this.title,
    required this.importDefinition,
    required this.onCommitImport,
    this.allowedExtensions = const <String>['csv', 'xlsx', 'json'],
    this.initialDuplicatePolicy = DuplicatePolicy.skip,
    this.initialBytes,
    this.initialFileName,
    this.onImportCompleted,
    this.showQuotaBanner = true,
    this.taskKey,
  });

  /// Screen title shown in the unified import top bar.
  final String title;

  /// Target schema and validation rules for inspecting and importing files.
  final ImportDefinition importDefinition;

  /// Handler that persists the validated file (streaming from a file path or
  /// in-memory bytes) and returns an [ImportResultReport].
  final UnifiedImportCommitCallback onCommitImport;

  /// Supported file extensions in the file picker.
  final List<String> allowedExtensions;

  /// Default duplicate resolution policy selected when a file is loaded.
  final DuplicatePolicy initialDuplicatePolicy;

  /// Optional pre-loaded file bytes (useful for testing or share-intent flows).
  final List<int>? initialBytes;

  /// Optional pre-loaded file name paired with [initialBytes].
  final String? initialFileName;

  /// Optional callback invoked after an import commits successfully.
  final void Function()? onImportCompleted;

  /// Whether to display the documents quota banner at the top of the screen.
  final bool showQuotaBanner;

  /// Optional stable key identifying a background import task so users can
  /// leave and re-enter the import screen to follow live progress.
  final String? taskKey;
}
