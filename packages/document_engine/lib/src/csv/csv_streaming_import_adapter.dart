import 'dart:async';
import 'dart:convert';

import 'package:csv/csv.dart';

import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../progress/cancellation_token.dart';
import '../streaming/streaming_import_adapter.dart';
import '../streaming/streaming_import_models.dart';
import 'csv_options.dart';

/// Fully incremental CSV parser backed by package:csv's chunked decoder.
class CsvStreamingImportAdapter implements StreamingImportAdapter {
  const CsvStreamingImportAdapter({this.options = const CsvImportOptions()});

  final CsvImportOptions options;

  @override
  String get formatId => 'csv';

  @override
  bool get isFullyStreaming => true;

  @override
  Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    await for (final row in _decodeRows(source, definition)) {
      cancellationToken?.throwIfCancelled();
      final headers = row
          .map((cell) => cell?.toString().trim() ?? '')
          .toList(growable: false);
      _validateHeaders(headers);
      return headers;
    }
    throw const DocumentParseFailure('CSV document is empty.');
  }

  @override
  Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
  }) async* {
    cancellationToken?.throwIfCancelled();
    List<String>? headers;
    var physicalRow = 0;
    try {
      await for (final row in _decodeRows(source, definition)) {
        cancellationToken?.throwIfCancelled();
        physicalRow++;
        if (headers == null) {
          headers = row
              .map((cell) => cell?.toString().trim() ?? '')
              .toList(growable: false);
          _validateHeaders(headers);
          continue;
        }
        if (physicalRow <= definition.skipHeaderRows) continue;

        final values = <String, Object?>{};
        for (var index = 0; index < headers.length; index++) {
          final value = index < row.length ? row[index] : null;
          values[headers[index]] = options.trimValues && value is String
              ? value.trim()
              : value;
        }
        yield RawImportRow(rowNumber: physicalRow, values: values);
      }
    } on FormatException catch (error) {
      throw DocumentParseFailure('Malformed CSV input: ${error.message}');
    }
    if (headers == null) {
      throw const DocumentParseFailure('CSV document is empty.');
    }
  }

  Stream<List<dynamic>> _decodeRows(
    StreamingImportSource source,
    ImportDefinition definition,
  ) async* {
    var firstChunk = true;
    final decodedChunks = source
        .openRead()
        .transform(const Utf8Decoder(allowMalformed: false))
        .transform(
          _CsvRecordSizeGuard(
            definition: definition,
            quote: options.quoteCharacter,
            escape: options.escapeCharacter ?? options.quoteCharacter,
            delimiters: options.fieldDelimiter == null && options.autoDetect
                ? const {',', ';', '\t', '|'}
                : {options.fieldDelimiter ?? ','},
          ),
        )
        .map((chunk) {
          if (!firstChunk) return chunk;
          firstChunk = false;
          return chunk.startsWith('\uFEFF') ? chunk.substring(1) : chunk;
        });
    final decoder = Csv(
      autoDetect: options.autoDetect,
      fieldDelimiter: options.fieldDelimiter ?? ',',
      quoteCharacter: options.quoteCharacter,
      escapeCharacter: options.escapeCharacter,
      skipEmptyLines: options.skipEmptyLines,
    ).decoder;
    try {
      await for (final row in decodedChunks.transform(decoder)) {
        yield row;
      }
    } on FormatException catch (error) {
      throw DocumentParseFailure('Malformed CSV input: ${error.message}');
    }
  }

  void _validateHeaders(List<String> headers) {
    final seen = <String>{};
    for (final header in headers) {
      if (header.isEmpty) {
        throw const DocumentParseFailure('CSV headers cannot be empty.');
      }
      if (!seen.add(header)) {
        throw DocumentParseFailure('Duplicate CSV header "$header".');
      }
    }
  }
}

/// Counts decoded CSV characters while chunks arrive, before the package CSV
/// decoder can grow its current field or multiline record buffer.
class _CsvRecordSizeGuard extends StreamTransformerBase<String, String> {
  const _CsvRecordSizeGuard({
    required this.definition,
    required this.quote,
    required this.escape,
    required this.delimiters,
  });

  final ImportDefinition definition;
  final String quote;
  final String escape;
  final Set<String> delimiters;

  @override
  Stream<String> bind(Stream<String> stream) async* {
    var recordLength = 0;
    var inQuotes = false;
    var quotePending = false;
    var escaped = false;
    var fieldStart = true;

    await for (final chunk in stream) {
      for (var index = 0; index < chunk.length; index++) {
        final char = chunk[index];
        recordLength++;
        definition.validateRecordSize(recordLength);

        if (inQuotes) {
          if (quotePending) {
            if (char == quote) {
              quotePending = false;
              continue;
            }
            inQuotes = false;
            quotePending = false;
          } else if (escaped) {
            escaped = false;
            continue;
          } else if (escape != quote && char == escape) {
            escaped = true;
            continue;
          } else if (char == quote) {
            quotePending = true;
            continue;
          } else {
            continue;
          }
        }

        if (fieldStart && char == quote) {
          inQuotes = true;
          fieldStart = false;
        } else if (delimiters.contains(char)) {
          fieldStart = true;
        } else if (char == '\n' || char == '\r') {
          recordLength = 0;
          fieldStart = true;
        } else {
          fieldStart = false;
        }
      }
      yield chunk;
    }
  }
}
