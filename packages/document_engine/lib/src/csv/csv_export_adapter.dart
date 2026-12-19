import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import '../export/export_adapter.dart';
import '../export/export_definition.dart';
import '../model/document_column.dart';
import '../model/document_dataset.dart';
import '../model/document_value.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'csv_options.dart';

/// Export adapter that serializes a [DocumentDataset] to CSV format.
class CsvExportAdapter implements ExportAdapter {
  const CsvExportAdapter({
    this.options = const CsvExportOptions(),
  });

  /// Options governing delimiters, UTF-8 BOM, and formula sanitization.
  final CsvExportOptions options;

  @override
  String get formatId => 'csv';

  @override
  String get primaryExtension => 'csv';

  @override
  String get mimeType => 'text/csv';

  @override
  Future<List<int>> export(
    DocumentDataset dataset,
    ExportDefinition definition, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    cancellationToken?.throwIfCancelled();

    final targetColumns = _resolveColumns(dataset, definition);
    final totalRows = dataset.length;
    const isWeb = bool.fromEnvironment('dart.library.js_interop');

    if (!isWeb && totalRows >= 1000 && onProgress == null) {
      final bytes = await Isolate.run(
        () => _encodeStreaming(
          dataset,
          definition,
          targetColumns,
          options,
        ),
      );
      cancellationToken?.throwIfCancelled();
      return bytes;
    }

    return _encodeStreaming(
      dataset,
      definition,
      targetColumns,
      options,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  static Uint8List _encodeStreaming(
    DocumentDataset dataset,
    ExportDefinition definition,
    List<DocumentColumn> targetColumns,
    CsvExportOptions options, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) {
    final out = BytesBuilder(copy: false);
    if (options.addUtf8Bom) {
      out.add(const [0xEF, 0xBB, 0xBF]);
    }

    final buf = StringBuffer();
    final delim = options.fieldDelimiter;
    final quote = options.quoteCharacter;
    final escape = options.escapeCharacter ?? quote;
    final eol = options.lineDelimiter;

    if (definition.includeHeaders) {
      for (var c = 0; c < targetColumns.length; c++) {
        if (c > 0) buf.write(delim);
        _writeCsvField(buf, targetColumns[c].label, delim, quote, escape);
      }
      buf.write(eol);
    }

    final totalRows = dataset.length;
    for (var i = 0; i < totalRows; i++) {
      if (i % 1000 == 0) {
        cancellationToken?.throwIfCancelled();
        onProgress?.call(
          DocumentProgress(
            phase: DocumentPhase.writing,
            current: i,
            total: totalRows,
            message: 'Exporting row ${i + 1} of $totalRows...',
          ),
        );
        if (buf.length > 0) {
          out.add(utf8.encode(buf.toString()));
          buf.clear();
        }
      }

      final row = dataset[i];
      for (var c = 0; c < targetColumns.length; c++) {
        if (c > 0) buf.write(delim);
        final docVal = row[targetColumns[c].id];
        final cell = _serializeValueStatic(docVal, definition, options);
        _writeCsvField(buf, cell, delim, quote, escape);
      }
      if (i < totalRows - 1 || totalRows > 0) {
        buf.write(eol);
      }
    }

    cancellationToken?.throwIfCancelled();
    if (buf.length > 0) {
      out.add(utf8.encode(buf.toString()));
    }
    return out.takeBytes();
  }

  static void _writeCsvField(
    StringBuffer buf,
    String value,
    String delim,
    String quote,
    String escape,
  ) {
    final needsQuote =
        value.contains(delim) ||
        value.contains(quote) ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuote) {
      buf.write(value);
      return;
    }
    buf.write(quote);
    if (value.contains(quote)) {
      buf.write(value.replaceAll(quote, '$escape$quote'));
    } else {
      buf.write(value);
    }
    buf.write(quote);
  }

  static String _serializeValueStatic(
    DocumentValue val,
    ExportDefinition definition,
    CsvExportOptions options,
  ) {
    if (val.isNull) return options.nullRepresentation;
    switch (val) {
      case TextDocumentValue(:final value):
        if (definition.protectFormulas || options.sanitizeFormulaInjection) {
          return ExportDefinition.sanitizeFormula(value);
        }
        return value;
      case IntDocumentValue(:final value):
        return value.toString();
      case DecimalDocumentValue(:final value):
        return value.toString();
      case DateDocumentValue(:final value):
        final y = value.year.toString().padLeft(4, '0');
        final m = value.month.toString().padLeft(2, '0');
        final d = value.day.toString().padLeft(2, '0');
        return '$y-$m-$d';
      case DateTimeDocumentValue(:final value):
        return value.toIso8601String();
      case BoolDocumentValue(:final value):
        return value ? 'true' : 'false';
      case NullDocumentValue():
        return options.nullRepresentation;
    }
  }

  List<DocumentColumn> _resolveColumns(
    DocumentDataset dataset,
    ExportDefinition definition,
  ) {
    if (definition.columns == null) {
      return dataset.definition.visibleColumns;
    }
    final result = <DocumentColumn>[];
    for (final colId in definition.columns!) {
      final col = dataset.definition.getColumn(colId);
      if (col != null) {
        result.add(col);
      }
    }
    return result;
  }
}
