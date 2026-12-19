import '../import/import_definition.dart';
import '../progress/cancellation_token.dart';
import 'streaming_import_models.dart';

/// Additive contract for adapters that can emit parsed rows incrementally.
abstract interface class StreamingImportAdapter {
  String get formatId;

  /// Whether the complete encoded/decoded document stays bounded while rows
  /// are consumed. Adapters must return false when their underlying library
  /// materializes a workbook or document internally.
  bool get isFullyStreaming;

  /// Reads source headers without consuming or retaining the complete source.
  Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  });

  Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  });
}
