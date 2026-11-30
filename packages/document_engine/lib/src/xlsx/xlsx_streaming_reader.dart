import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../progress/cancellation_token.dart';
import '../streaming/streaming_import_models.dart';
import 'xlsx_options.dart';

class XlsxStreamingReader {
  static const bool isSupported = true;
  static const int _xmlPartLimit = 4 * 1024 * 1024;

  static Future<List<String>> inspectHeaders(
    StreamingImportSource source,
    ImportDefinition definition,
    XlsxImportOptions options,
    CancellationToken? cancellationToken,
  ) async {
    final reader = await _XlsxReader.open(source, definition, options);
    try {
      await for (final item in reader.scan(cancellationToken)) {
        if (item.$1 != null) return item.$1!;
      }
      throw const DocumentParseFailure(
        'Excel workbook sheet contains no rows to inspect headers from.',
      );
    } finally {
      await reader.close();
    }
  }

  static Stream<RawImportRow> parseRows(
    StreamingImportSource source,
    ImportDefinition definition,
    XlsxImportOptions options,
    CancellationToken? cancellationToken,
  ) async* {
    final reader = await _XlsxReader.open(source, definition, options);
    try {
      await for (final item in reader.scan(cancellationToken)) {
        final row = item.$2;
        if (row != null) yield row;
      }
    } finally {
      await reader.close();
    }
  }
}

class _XlsxReader {
  _XlsxReader({
    required this.temporaryDirectory,
    required this.archive,
    required this.input,
    required this.worksheetPath,
    required this.sharedStrings,
    required this.dateStyleIds,
    required this.definition,
    required this.options,
  });

  final Directory temporaryDirectory;
  final Archive archive;
  final InputFileStream input;
  final String worksheetPath;
  final List<String> sharedStrings;
  final Set<int> dateStyleIds;
  final ImportDefinition definition;
  final XlsxImportOptions options;
  var _closed = false;

  static Future<_XlsxReader> open(
    StreamingImportSource source,
    ImportDefinition definition,
    XlsxImportOptions options,
  ) async {
    final directory = await Directory.systemTemp.createTemp(
      'xlsx_stream_import_',
    );
    InputFileStream? input;
    Archive? archive;
    try {
      final workbookPath = await _copyOrUseSource(
        source,
        definition,
        File('${directory.path}/source.xlsx'),
      );
      input = InputFileStream(workbookPath);
      input.open();
      archive = ZipDecoder().decodeStream(input);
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

      final workbookDocument = _readSmallXml(
        archive,
        'xl/workbook.xml',
        directory,
      );
      final relationshipDocument = _readSmallXml(
        archive,
        'xl/_rels/workbook.xml.rels',
        directory,
      );
      final worksheetPath = _resolveWorksheetPath(
        workbookDocument,
        relationshipDocument,
        options.sheetName,
      );
      final sharedFile = archive.findFile('xl/sharedStrings.xml');
      final sharedStrings = sharedFile == null
          ? const <String>[]
          : await _readSharedStrings(
              _extract(archive, 'xl/sharedStrings.xml', directory),
              options,
            );
      final dateStyleIds = _readDateStyles(archive);
      return _XlsxReader(
        temporaryDirectory: directory,
        archive: archive,
        input: input,
        worksheetPath: worksheetPath,
        sharedStrings: sharedStrings,
        dateStyleIds: dateStyleIds,
        definition: definition,
        options: options,
      );
    } on DocumentFailure {
      archive?.clearSync();
      input?.closeSync();
      if (directory.existsSync()) directory.deleteSync(recursive: true);
      rethrow;
    } on Object catch (error) {
      archive?.clearSync();
      input?.closeSync();
      if (directory.existsSync()) directory.deleteSync(recursive: true);
      throw DocumentParseFailure('Failed to open XLSX workbook: $error');
    }
  }

  Stream<(List<String>?, RawImportRow?)> scan(
    CancellationToken? cancellationToken,
  ) async* {
    final file = _extract(archive, worksheetPath, temporaryDirectory);
    List<String>? headers;
    var physicalRowIndex = 0;
    var importedRowCount = 0;
    var rowNumber = 0;
    var cellColumn = 0;
    var cellType = '';
    var cellStyleId = 0;
    var readingValue = false;
    var currentText = StringBuffer();
    var cellValues = <int, Object?>{};
    var maxColumn = -1;
    var maxCharactersInRecord = 0;

    await for (final eventGroup
        in file
            .openRead()
            .transform(utf8.decoder)
            .toXmlEvents(validateDocument: true, validateNesting: true)) {
      cancellationToken?.throwIfCancelled();
      for (final event in eventGroup) {
        if (event is XmlStartElementEvent) {
          switch (event.name) {
            case 'row':
              rowNumber =
                  int.tryParse(_attribute(event, 'r') ?? '') ??
                  physicalRowIndex + 1;
              cellValues = <int, Object?>{};
              maxColumn = -1;
              maxCharactersInRecord = 0;
            case 'c':
              cellColumn = _columnIndex(_attribute(event, 'r') ?? 'A1');
              cellType = _attribute(event, 't') ?? '';
              cellStyleId = int.tryParse(_attribute(event, 's') ?? '') ?? 0;
              currentText = StringBuffer();
            case 'v':
            case 't':
              readingValue = true;
              currentText = StringBuffer();
          }
        } else if (event is XmlTextEvent && readingValue) {
          currentText.write(event.value);
          final maxRecordCharacters = definition.maxRecordCharacters;
          if (maxRecordCharacters != null &&
              currentText.length > maxRecordCharacters) {
            throw DocumentValidationFailure(
              'Excel record exceeds the $maxRecordCharacters-character limit.',
            );
          }
        } else if (event is XmlEndElementEvent) {
          switch (event.name) {
            case 'v':
            case 't':
              readingValue = false;
            case 'c':
              final value = _cellValue(
                currentText.toString(),
                cellType,
                cellStyleId,
              );
              cellValues[cellColumn] = value;
              if (cellColumn > maxColumn) maxColumn = cellColumn;
              maxCharactersInRecord += value is String ? value.length : 0;
              final maxRecordCharacters = definition.maxRecordCharacters;
              if (maxRecordCharacters != null &&
                  maxCharactersInRecord > maxRecordCharacters) {
                throw DocumentValidationFailure(
                  'Excel record exceeds the $maxRecordCharacters-character limit.',
                );
              }
            case 'row':
              physicalRowIndex++;
              final width = maxColumn + 1;
              if (headers == null) {
                headers = List<String>.generate(
                  width,
                  (index) => (cellValues[index]?.toString() ?? '').trim(),
                );
                _validateHeaders(headers);
                yield (headers, null);
              } else if (physicalRowIndex > definition.skipHeaderRows) {
                importedRowCount++;
                final maxRows = definition.maxRows;
                if (maxRows != null && importedRowCount > maxRows) {
                  throw DocumentValidationFailure(
                    'Document contains more than $maxRows rows.',
                  );
                }
                var hasAnyValue = false;
                final values = <String, Object?>{};
                for (var index = 0; index < headers.length; index++) {
                  final value = cellValues[index];
                  if (value != null && value.toString().isNotEmpty) {
                    hasAnyValue = true;
                  }
                  values[headers[index]] = value;
                }
                if (!options.skipEmptyRows || hasAnyValue) {
                  yield (
                    null,
                    RawImportRow(rowNumber: rowNumber, values: values),
                  );
                }
              }
          }
        }
      }
    }
    if (headers == null) {
      throw const DocumentParseFailure(
        'Excel workbook sheet contains no rows to inspect headers from.',
      );
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    archive.clearSync();
    input.closeSync();
    if (temporaryDirectory.existsSync()) {
      await temporaryDirectory.delete(recursive: true);
    }
  }

  Object? _cellValue(String text, String type, int styleId) {
    final value = options.trimText ? text.trim() : text;
    return switch (type) {
      's' => _sharedString(value),
      'inlineStr' || 'str' => value,
      'b' => value == '1' || value.toLowerCase() == 'true',
      'e' => value,
      _ when dateStyleIds.contains(styleId) => _excelDate(value),
      _ => value.isEmpty ? null : value,
    };
  }

  Object? _sharedString(String value) {
    final index = int.tryParse(value);
    if (index == null || index < 0 || index >= sharedStrings.length) {
      throw const DocumentParseFailure(
        'XLSX cell references a missing shared string.',
      );
    }
    return sharedStrings[index];
  }

  static DateTime? _excelDate(String value) {
    final serial = double.tryParse(value);
    if (serial == null || !serial.isFinite) return null;
    return DateTime.utc(1899, 12, 30).add(
      Duration(milliseconds: (serial * Duration.millisecondsPerDay).round()),
    );
  }

  static Future<String> _copyOrUseSource(
    StreamingImportSource source,
    ImportDefinition definition,
    File destination,
  ) async {
    final existingPath = source.filePath;
    if (existingPath != null && File(existingPath).existsSync()) {
      final size = File(existingPath).lengthSync();
      definition.validateFileSize(size);
      return existingPath;
    }
    final sink = destination.openWrite();
    var size = 0;
    try {
      await for (final chunk in source.openRead()) {
        size += chunk.length;
        definition.validateFileSize(size);
        sink.add(chunk);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return destination.path;
  }

  static XmlDocument _readSmallXml(
    Archive archive,
    String name,
    Directory directory,
  ) {
    final entry = archive.findFile(name);
    if (entry == null) {
      throw DocumentParseFailure('XLSX workbook is missing $name.');
    }
    if (entry.size > XlsxStreamingReader._xmlPartLimit) {
      throw DocumentValidationFailure('XLSX part $name is too large.');
    }
    final bytes = entry.readBytes();
    if (bytes == null) {
      throw DocumentParseFailure('XLSX workbook part $name is unreadable.');
    }
    return XmlDocument.parse(utf8.decode(bytes));
  }

  static String _resolveWorksheetPath(
    XmlDocument workbook,
    XmlDocument relationships,
    String? requestedSheet,
  ) {
    final sheets = workbook.descendants.whereType<XmlElement>().where(
      (element) => element.name.local == 'sheet',
    );
    XmlElement? selected;
    for (final sheet in sheets) {
      if (requestedSheet == null ||
          sheet.getAttribute('name') == requestedSheet) {
        selected = sheet;
        break;
      }
    }
    if (selected == null) {
      throw DocumentParseFailure(
        requestedSheet == null
            ? 'XLSX workbook contains no worksheets.'
            : 'XLSX sheet "$requestedSheet" was not found.',
      );
    }
    final relationshipId = selected.getAttribute('r:id');
    if (relationshipId == null) {
      throw const DocumentParseFailure('XLSX sheet has no relationship id.');
    }
    for (final relation in relationships.descendants.whereType<XmlElement>()) {
      if (relation.name.local != 'Relationship' ||
          relation.getAttribute('Id') != relationshipId) {
        continue;
      }
      final target = relation.getAttribute('Target');
      if (target == null) break;
      final normalized = target.replaceAll(r'\', '/');
      if (normalized.startsWith('/')) return normalized.substring(1);
      return normalized.startsWith('xl/') ? normalized : 'xl/$normalized';
    }
    throw DocumentParseFailure(
      'XLSX sheet relationship "$relationshipId" was not found.',
    );
  }

  static File _extract(Archive archive, String name, Directory directory) {
    final entry = archive.findFile(name);
    if (entry == null) {
      throw DocumentParseFailure('XLSX workbook is missing $name.');
    }
    final file = File('${directory.path}/${name.replaceAll('/', '_')}');
    final output = OutputFileStream(file.path, bufferSize: 64 * 1024);
    output.open();
    try {
      entry.writeContent(output, freeMemory: false);
    } finally {
      output.closeSync();
    }
    return file;
  }

  static Future<List<String>> _readSharedStrings(
    File file,
    XlsxImportOptions options,
  ) async {
    final strings = <String>[];
    var inString = false;
    var inText = false;
    var current = StringBuffer();
    var totalCharacters = 0;
    await for (final group
        in file
            .openRead()
            .transform(utf8.decoder)
            .toXmlEvents(validateDocument: true, validateNesting: true)) {
      for (final event in group) {
        if (event is XmlStartElementEvent) {
          if (event.name == 'si') {
            inString = true;
            current = StringBuffer();
          } else if (inString && event.name == 't') {
            inText = true;
          }
        } else if (event is XmlTextEvent && inString && inText) {
          current.write(event.value);
          totalCharacters += event.value.length;
          if (totalCharacters > options.maxSharedStringCharacters) {
            throw DocumentValidationFailure(
              'XLSX shared strings exceed the '
              '${options.maxSharedStringCharacters}-character memory limit.',
            );
          }
        } else if (event is XmlEndElementEvent) {
          if (event.name == 't') {
            inText = false;
          } else if (event.name == 'si' && inString) {
            strings.add(current.toString());
            inString = false;
            if (strings.length > options.maxSharedStringCount) {
              throw DocumentValidationFailure(
                'XLSX shared string count exceeds '
                '${options.maxSharedStringCount}.',
              );
            }
          }
        }
      }
    }
    return strings;
  }

  static Set<int> _readDateStyles(Archive archive) {
    final stylesFile = archive.findFile('xl/styles.xml');
    if (stylesFile == null) return <int>{};
    if (stylesFile.size > XlsxStreamingReader._xmlPartLimit) {
      throw const DocumentValidationFailure('XLSX styles part is too large.');
    }
    final document = XmlDocument.parse(utf8.decode(stylesFile.readBytes()!));
    final customFormats = <int, String>{};
    for (final element in document.descendants.whereType<XmlElement>()) {
      if (element.name.local == 'numFmt') {
        final id = int.tryParse(element.getAttribute('numFmtId') ?? '');
        final format = element.getAttribute('formatCode');
        if (id != null && format != null) customFormats[id] = format;
      }
    }
    final dateFormatIds = <int>{
      for (var id = 14; id <= 22; id++) id,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      45,
      46,
      47,
    };
    for (final entry in customFormats.entries) {
      final format = entry.value
          .replaceAll(RegExp('"[^"]*"'), '')
          .replaceAll(RegExp(r'\\.'), '')
          .replaceAll(RegExp(r'\[[^\]]*\]'), '');
      if (RegExp('[ymdhHs]').hasMatch(format)) dateFormatIds.add(entry.key);
    }
    final xfs = document.descendants
        .whereType<XmlElement>()
        .where((element) => element.name.local == 'cellXfs')
        .firstOrNull;
    if (xfs == null) return <int>{};
    final result = <int>{};
    var styleIndex = 0;
    for (final xf in xfs.childElements.where(
      (element) => element.name.local == 'xf',
    )) {
      final numFmtId = int.tryParse(xf.getAttribute('numFmtId') ?? '0') ?? 0;
      if (dateFormatIds.contains(numFmtId)) result.add(styleIndex);
      styleIndex++;
    }
    return result;
  }

  static String? _attribute(XmlStartElementEvent event, String name) {
    for (final attribute in event.attributes) {
      if (attribute.name == name) return attribute.value;
    }
    return null;
  }

  static int _columnIndex(String cellReference) {
    var index = 0;
    for (final code in cellReference.codeUnits) {
      if (code < 65 || code > 90) break;
      index = index * 26 + code - 64;
    }
    return index > 0 ? index - 1 : 0;
  }

  static void _validateHeaders(List<String> headers) {
    final seen = <String>{};
    for (final header in headers) {
      if (header.isEmpty) {
        throw const DocumentParseFailure('Excel headers cannot be empty.');
      }
      if (!seen.add(header)) {
        throw DocumentParseFailure(
          'Duplicate Excel header "$header" would overwrite column data.',
        );
      }
    }
  }
}
