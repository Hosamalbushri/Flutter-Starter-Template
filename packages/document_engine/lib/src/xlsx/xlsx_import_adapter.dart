import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:excel_plus/excel_plus.dart';

import '../failure/document_failure.dart';
import '../import/import_adapter.dart';
import '../import/import_definition.dart';
import '../import/import_plan.dart';
import '../import/table_import_processor.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'xlsx_options.dart';

/// Import adapter for reading Excel (.xlsx and .xls) workbooks.
class XlsxImportAdapter implements ImportAdapter {
  const XlsxImportAdapter({
    this.options = const XlsxImportOptions(),
    this.processor = const TableImportProcessor(),
  });

  static const int isolateThresholdBytes = 64 * 1024;

  /// Options controlling sheet selection, trimming, and empty row skipping.
  final XlsxImportOptions options;

  /// Underlying tabular validation processor.
  final TableImportProcessor processor;

  @override
  String get formatId => 'xlsx';

  @override
  List<String> get supportedExtensions => const ['.xlsx', '.xls'];

  @override
  Future<List<String>> inspectHeaders(
    List<int> bytes, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    _validateDefaultFileSize(bytes.length);

    if (bytes.length >= isolateThresholdBytes) {
      final headers = await Isolate.run(() => _inspectHeadersSync(bytes));
      cancellationToken?.throwIfCancelled();
      return headers;
    }
    return _inspectHeadersSync(bytes);
  }

  List<String> _inspectHeadersSync(List<int> bytes) {
    final excel = _decodeWorkbook(bytes);
    final sheet = _resolveSheet(excel);
    final rows = sheet.rows;

    if (rows.isEmpty) {
      throw const DocumentParseFailure(
        'Excel workbook sheet contains no rows to inspect headers from.',
      );
    }

    final headerRow = rows.first;
    final headers = <String>[];
    for (final cell in headerRow) {
      final raw = _extractCellValue(cell?.value);
      headers.add(raw?.toString().trim() ?? '');
    }
    _validateHeaders(headers);
    return headers;
  }

  @override
  Future<ImportPlan> preparePlan(
    List<int> bytes,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    cancellationToken?.throwIfCancelled();
    definition.validateFileSize(bytes.length);

    onProgress?.call(
      const DocumentProgress(
        phase: DocumentPhase.reading,
        current: 0,
        total: 100,
        message: 'Opening Excel workbook...',
      ),
    );

    final canMoveWholePlan = definition.targetDefinition.columns.every(
      (column) => column.validator == null,
    );
    if (bytes.length >= isolateThresholdBytes && canMoveWholePlan) {
      final plan = await Isolate.run(
        () => _preparePlanSync(bytes, definition),
      );
      cancellationToken?.throwIfCancelled();
      return plan;
    }

    if (bytes.length >= isolateThresholdBytes) {
      final rawRowMaps = await Isolate.run(
        () => _extractRawRowMapsSync(
          bytes,
          skipHeaderRows: definition.skipHeaderRows,
          maxRows: definition.maxRows,
        ),
      );
      cancellationToken?.throwIfCancelled();

      if (rawRowMaps.isEmpty) {
        return const ImportPlan(
          totalInspected: 0,
          validRows: [],
          invalidRows: [],
          warnings: [],
          canCommit: false,
        );
      }

      return processor.processRows(
        rawRows: rawRowMaps,
        definition: definition,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );
    }

    return _preparePlanSync(
      bytes,
      definition,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  List<Map<String, Object?>> _extractRawRowMapsSync(
    List<int> bytes, {
    required int skipHeaderRows,
    required int? maxRows,
  }) {
    final excel = _decodeWorkbook(bytes);
    final sheet = _resolveSheet(excel);
    final rows = sheet.rows;

    if (rows.isEmpty) return const [];

    final headerRow = rows.first;
    final headers = <String>[];
    for (final cell in headerRow) {
      final raw = _extractCellValue(cell?.value);
      headers.add(raw?.toString().trim() ?? '');
    }
    _validateHeaders(headers);

    final skip = skipHeaderRows > 0 ? skipHeaderRows : 1;
    final dataRows = rows.length > skip ? rows.sublist(skip) : <List<Data?>>[];
    _validateRowCount(dataRows.length, maxRows);

    final rawRowMaps = <Map<String, Object?>>[];
    for (var i = 0; i < dataRows.length; i++) {
      final row = dataRows[i];
      final map = <String, Object?>{};
      var hasAnyValue = false;

      for (var colIdx = 0; colIdx < headers.length; colIdx++) {
        final header = headers[colIdx];
        if (colIdx < row.length) {
          final cellValue = _extractCellValue(row[colIdx]?.value);
          if (cellValue != null) hasAnyValue = true;
          map[header] = cellValue;
        } else {
          map[header] = null;
        }
      }

      if (!options.skipEmptyRows || hasAnyValue) {
        rawRowMaps.add(map);
      }
    }
    return rawRowMaps;
  }

  ImportPlan _preparePlanSync(
    List<int> bytes,
    ImportDefinition definition, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) {
    final excel = _decodeWorkbook(bytes);
    cancellationToken?.throwIfCancelled();

    final sheet = _resolveSheet(excel);
    final rows = sheet.rows;

    if (rows.isEmpty) {
      return const ImportPlan(
        totalInspected: 0,
        validRows: [],
        invalidRows: [],
        warnings: [],
        canCommit: false,
      );
    }

    final headerRow = rows.first;
    final headers = <String>[];
    for (final cell in headerRow) {
      final raw = _extractCellValue(cell?.value);
      headers.add(raw?.toString().trim() ?? '');
    }
    _validateHeaders(headers);

    final skipRows = definition.skipHeaderRows > 0
        ? definition.skipHeaderRows
        : 1;
    final dataRows = rows.length > skipRows
        ? rows.sublist(skipRows)
        : <List<Data?>>[];
    _validateRowCount(dataRows.length, definition.maxRows);

    final rawRowMaps = <Map<String, Object?>>[];
    for (var i = 0; i < dataRows.length; i++) {
      final row = dataRows[i];
      final map = <String, Object?>{};
      var hasAnyValue = false;

      for (var colIdx = 0; colIdx < headers.length; colIdx++) {
        final header = headers[colIdx];
        if (colIdx < row.length) {
          final cellValue = _extractCellValue(row[colIdx]?.value);
          if (cellValue != null) hasAnyValue = true;
          map[header] = cellValue;
        } else {
          map[header] = null;
        }
      }

      if (!options.skipEmptyRows || hasAnyValue) {
        rawRowMaps.add(map);
      }
    }

    return processor.processRows(
      rawRows: rawRowMaps,
      definition: definition,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  void _validateDefaultFileSize(int byteLength) {
    if (byteLength > ImportDefinition.defaultMaxFileBytes) {
      throw DocumentValidationFailure(
        'Document is too large ($byteLength bytes); maximum is '
        '${ImportDefinition.defaultMaxFileBytes} bytes.',
      );
    }
  }

  void _validateRowCount(int rowCount, int? limit) {
    if (limit != null && rowCount > limit) {
      throw DocumentValidationFailure(
        'Document contains $rowCount rows; maximum is $limit rows.',
      );
    }
  }

  Excel _decodeWorkbook(List<int> bytes) {
    _validateUncompressedSize(bytes);
    try {
      return Excel.decodeBytes(bytes);
    } on Exception catch (e) {
      throw DocumentParseFailure(
        'Failed to parse Excel workbook: $e',
      );
    }
  }

  void _validateUncompressedSize(List<int> bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: false);
    } on Object catch (e) {
      throw DocumentParseFailure('Failed to read Excel archive: $e');
    }
    var uncompressedBytes = 0;
    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      if (entry.size < 0) {
        throw const DocumentParseFailure(
          'XLSX archive contains an invalid entry size.',
        );
      }
      uncompressedBytes += entry.size;
      if (uncompressedBytes > options.maxUncompressedBytes) {
        throw DocumentValidationFailure(
          'Expanded XLSX content exceeds the '
          '${options.maxUncompressedBytes}-byte safety limit.',
        );
      }
    }
  }

  Sheet _resolveSheet(Excel excel) {
    if (options.sheetName != null &&
        excel.tables.containsKey(options.sheetName)) {
      return excel.tables[options.sheetName]!;
    }
    if (excel.tables.isNotEmpty) {
      return excel.tables.values.first;
    }
    throw const DocumentParseFailure(
      'Excel workbook contains no readable sheets.',
    );
  }

  Object? _extractCellValue(CellValue? val) {
    if (val == null) return null;
    switch (val) {
      case TextCellValue(:final value):
        final text = value.toString();
        return options.trimText ? text.trim() : text;
      case IntCellValue(:final value):
        return value;
      case DoubleCellValue(:final value):
        return value;
      case DateCellValue():
        return val.asDateTimeUtc();
      case DateTimeCellValue():
        return val.asDateTimeUtc();
      case BoolCellValue(:final value):
        return value;
      case FormulaCellValue(:final cachedValue):
        return cachedValue ?? val.toString();
      case TimeCellValue():
        return val.toString();
      case CellErrorValue():
        return null;
    }
  }

  void _validateHeaders(List<String> headers) {
    final seen = <String>{};
    for (final header in headers) {
      if (header.isEmpty) {
        throw const DocumentParseFailure(
          'Excel headers cannot be empty.',
        );
      }
      if (!seen.add(header)) {
        throw DocumentParseFailure(
          'Duplicate Excel header "$header" would overwrite column data.',
        );
      }
    }
  }
}
