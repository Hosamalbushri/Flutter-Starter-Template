import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../progress/cancellation_token.dart';
import '../streaming/streaming_import_adapter.dart';
import '../streaming/streaming_import_models.dart';
import 'xlsx_options.dart';
import 'xlsx_streaming_reader_stub.dart'
    if (dart.library.io) 'xlsx_streaming_reader.dart';

/// Bounded-memory XLSX reader. It expands worksheet XML to temporary files and
/// emits one worksheet row at a time; shared strings have an explicit memory
/// budget. Legacy XLS binary files remain on the buffered adapter.
class XlsxStreamingImportAdapter implements StreamingImportAdapter {
  const XlsxStreamingImportAdapter({this.options = const XlsxImportOptions()});

  final XlsxImportOptions options;

  @override
  String get formatId => 'xlsx';

  @override
  bool get isFullyStreaming => XlsxStreamingReader.isSupported;

  @override
  Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async {
    if (!isFullyStreaming) {
      throw const DocumentValidationFailure(
        'Streaming XLSX import is unavailable on this platform.',
      );
    }
    cancellationToken?.throwIfCancelled();
    final headers = await XlsxStreamingReader.inspectHeaders(
      source,
      definition,
      options,
      cancellationToken,
    );
    cancellationToken?.throwIfCancelled();
    return headers;
  }

  @override
  Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) {
    if (!isFullyStreaming) {
      return Stream.error(
        const DocumentValidationFailure(
          'Streaming XLSX import is unavailable on this platform.',
        ),
      );
    }
    return XlsxStreamingReader.parseRows(
      source,
      definition,
      options,
      cancellationToken,
    );
  }
}
