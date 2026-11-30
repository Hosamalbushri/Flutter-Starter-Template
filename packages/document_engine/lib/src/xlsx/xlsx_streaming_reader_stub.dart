import 'dart:async';

import '../import/import_definition.dart';
import '../progress/cancellation_token.dart';
import '../streaming/streaming_import_models.dart';
import 'xlsx_options.dart';

class XlsxStreamingReader {
  static const bool isSupported = false;

  static Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition,
    XlsxImportOptions options,
    CancellationToken? cancellationToken,
  ) =>
      throw UnsupportedError('Streaming XLSX is unavailable on this platform.');

  static Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition,
    XlsxImportOptions options,
    CancellationToken? cancellationToken,
  ) => Stream.error(
    UnsupportedError('Streaming XLSX is unavailable on this platform.'),
  );
}
