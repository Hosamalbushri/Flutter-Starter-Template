import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import '../export/export_adapter.dart';
import '../export/export_definition.dart';
import '../model/document_column.dart';
import '../model/document_dataset.dart';
import '../model/document_value.dart';
import '../numerics/decimal_number.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'json_options.dart';

/// Export adapter that serializes a [DocumentDataset] to structured JSON.
class JsonExportAdapter implements ExportAdapter {
  const JsonExportAdapter({
    this.options = const JsonExportOptions(),
  });

  /// Options governing indentation, keys, and metadata wrapping.
  final JsonExportOptions options;

  @override
  String get formatId => 'json';

  @override
  String get primaryExtension => 'json';

  @override
  String get mimeType => 'application/json';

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
        () => _encodeStreamingJson(
          dataset,
          targetColumns,
          options,
        ),
      );
      cancellationToken?.throwIfCancelled();
      return bytes;
    }

    return _encodeStreamingJson(
      dataset,
      targetColumns,
      options,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  static Uint8List _encodeStreamingJson(
    DocumentDataset dataset,
    List<DocumentColumn> targetColumns,
    JsonExportOptions options, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) {
    final totalRows = dataset.length;
    final usePretty = options.prettyPrint && totalRows <= 5000;
    final utf8Encoder = usePretty
        ? JsonUtf8Encoder(options.indent)
        : JsonUtf8Encoder();
    final out = BytesBuilder(copy: false);

    if (options.includeMetadata) {
      final meta = <String, dynamic>{
        'title': dataset.definition.title,
        'id': dataset.definition.id,
        'totalRows': totalRows,
        if (dataset.definition.metadata.author != null)
          'author': dataset.definition.metadata.author,
        if (dataset.definition.metadata.customAttributes.isNotEmpty)
          'attributes': dataset.definition.metadata.customAttributes,
      };
      out.add(utf8.encode(usePretty ? '{\n  "metadata": ' : '{"metadata":'));
      out.add(utf8Encoder.convert(meta));
      out.add(utf8.encode(usePretty ? ',\n  "rows": [' : ',"rows":['));
    } else {
      out.add(const [0x5B]); // '['
    }

    final keys = [
      for (final col in targetColumns)
        options.useColumnLabelsAsKeys ? col.label : col.id,
    ];
    final reusableRecord = <String, dynamic>{};

    for (var i = 0; i < totalRows; i++) {
      if (i % 1000 == 0) {
        cancellationToken?.throwIfCancelled();
        onProgress?.call(
          DocumentProgress(
            phase: DocumentPhase.writing,
            current: i,
            total: totalRows,
            message: 'Exporting JSON row ${i + 1} of $totalRows...',
          ),
        );
      }

      if (i > 0) {
        out.add(const [0x2C]); // ','
      }
      final row = dataset[i];
      for (var c = 0; c < targetColumns.length; c++) {
        final col = targetColumns[c];
        reusableRecord[keys[c]] = _serializeValueStatic(row[col.id], col.type);
      }
      out.add(utf8Encoder.convert(reusableRecord));
    }

    cancellationToken?.throwIfCancelled();
    if (options.includeMetadata) {
      out.add(utf8.encode(usePretty ? ']\n}' : ']}'));
    } else {
      out.add(const [0x5D]); // ']'
    }
    return out.takeBytes();
  }

  static dynamic _serializeValueStatic(
    DocumentValue val,
    ColumnType columnType,
  ) {
    if (val.isNull) return null;
    switch (val) {
      case TextDocumentValue(:final value):
        return value;
      case IntDocumentValue(:final value):
        return value;
      case DecimalDocumentValue(:final value):
        final d = value.toDouble();
        if (DecimalNumber.parse(d.toString()) == value) {
          return d;
        }
        return value.toString();
      case BoolDocumentValue(:final value):
        return value;
      case DateDocumentValue(:final value):
        final y = value.year.toString().padLeft(4, '0');
        final m = value.month.toString().padLeft(2, '0');
        final d = value.day.toString().padLeft(2, '0');
        return '$y-$m-$d';
      case DateTimeDocumentValue(:final value):
        if (columnType == ColumnType.date) {
          final y = value.year.toString().padLeft(4, '0');
          final m = value.month.toString().padLeft(2, '0');
          final d = value.day.toString().padLeft(2, '0');
          return '$y-$m-$d';
        }
        return value.toIso8601String();
      case NullDocumentValue():
        return null;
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
