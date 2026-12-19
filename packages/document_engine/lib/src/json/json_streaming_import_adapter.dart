import 'dart:convert';

import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../progress/cancellation_token.dart';
import '../streaming/streaming_import_adapter.dart';
import '../streaming/streaming_import_models.dart';

/// Incrementally parses a top-level JSON array of objects.
///
/// Only the current object is buffered. Object-wrapped arrays (for example
/// `{ "data": [...] }`) remain available through the legacy JSON adapter, but are
/// deliberately not advertised as fully streaming.
class JsonStreamingImportAdapter implements StreamingImportAdapter {
  const JsonStreamingImportAdapter();

  @override
  String get formatId => 'json';

  @override
  bool get isFullyStreaming => true;

  @override
  Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async {
    await for (final row in parseRows(
      source,
      definition,
      cancellationToken: cancellationToken,
    )) {
      return row.values.keys.toList(growable: false);
    }
    return const [];
  }

  @override
  Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async* {
    var arrayStarted = false;
    var arrayEnded = false;
    var expectingValue = true;
    var inObject = false;
    var inString = false;
    var escaped = false;
    var depth = 0;
    var rowNumber = 0;
    StringBuffer? object;

    try {
      final chunks = source.openRead().transform(
        const Utf8Decoder(allowMalformed: false),
      );
      await for (var chunk in chunks) {
        cancellationToken?.throwIfCancelled();
        if (!arrayStarted && chunk.startsWith('\uFEFF')) {
          chunk = chunk.substring(1);
        }
        for (var index = 0; index < chunk.length; index++) {
          final char = chunk[index];
          if (arrayEnded) {
            if (char.trim().isNotEmpty) {
              throw const DocumentParseFailure(
                'Unexpected content after the JSON array.',
              );
            }
            continue;
          }

          if (!arrayStarted) {
            if (char.trim().isEmpty) continue;
            if (char != '[') {
              throw const DocumentParseFailure(
                'Streaming JSON requires a top-level array of objects.',
              );
            }
            arrayStarted = true;
            continue;
          }

          if (!inObject) {
            if (char.trim().isEmpty) continue;
            if (char == ']') {
              if (!expectingValue && rowNumber > 0) {
                arrayEnded = true;
                continue;
              }
              if (rowNumber == 0) {
                arrayEnded = true;
                continue;
              }
              throw const DocumentParseFailure('Trailing comma in JSON array.');
            }
            if (!expectingValue) {
              if (char == ',') {
                expectingValue = true;
                continue;
              }
              throw const DocumentParseFailure(
                'Expected a comma between JSON records.',
              );
            }
            if (char != '{') {
              throw const DocumentParseFailure(
                'Every streaming JSON record must be an object.',
              );
            }
            inObject = true;
            expectingValue = false;
            depth = 1;
            object = StringBuffer()..write(char);
            continue;
          }

          object!.write(char);
          definition.validateRecordSize(object.length);
          if (inString) {
            if (escaped) {
              escaped = false;
            } else if (char == r'\') {
              escaped = true;
            } else if (char == '"') {
              inString = false;
            }
            continue;
          }
          if (char == '"') {
            inString = true;
          } else if (char == '{' || char == '[') {
            depth++;
          } else if (char == '}' || char == ']') {
            depth--;
            if (depth == 0) {
              final decoded = jsonDecode(object.toString());
              if (decoded is! Map) {
                throw const DocumentParseFailure(
                  'Every streaming JSON record must be an object.',
                );
              }
              rowNumber++;
              yield RawImportRow(
                rowNumber: rowNumber,
                values: decoded.map(
                  (key, value) => MapEntry(key.toString(), value),
                ),
              );
              inObject = false;
              object = null;
            }
          }
        }
      }
    } on FormatException catch (error) {
      throw DocumentParseFailure('Malformed JSON input: ${error.message}');
    }

    if (!arrayStarted || !arrayEnded || inObject || inString) {
      throw const DocumentParseFailure('Incomplete JSON array.');
    }
  }
}
