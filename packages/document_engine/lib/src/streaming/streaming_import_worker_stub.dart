import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../import/import_persistence_adapter.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'streaming_import_models.dart';

class StreamingImportWorker {
  const StreamingImportWorker();

  static Future<StreamingImportResult> execute({
    required String filePath,
    required String format,
    required ImportDefinition definition,
    required ImportPersistenceAdapter persistence,
    StreamingImportOptions options = const StreamingImportOptions(),
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) => Future.error(
    const DocumentValidationFailure(
      'Worker isolate streaming is not available on this platform.',
    ),
  );
}
