import 'dart:convert';
import 'dart:typed_data';

import '../export/export_definition.dart';
import '../model/document_column.dart';
import '../model/document_dataset.dart';
import '../model/document_value.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'xlsx_options.dart';
import 'xlsx_zlib_stub.dart' if (dart.library.io) 'xlsx_zlib_native.dart';

/// High-speed streaming OOXML (.xlsx) writer using inline strings (`t="inlineStr"`)
/// and native `zlib` raw DEFLATE compression, avoiding DOM & shared-strings maps.
abstract final class XlsxStreamingWriter {
  static Uint8List writeDataset(
    DocumentDataset dataset,
    ExportDefinition definition,
    List<DocumentColumn> targetColumns,
    XlsxExportOptions options, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) {
    final sheetName = _sanitizeSheetName(
      definition.sheetName.isNotEmpty
          ? definition.sheetName
          : options.defaultSheetName,
    );
    final sheetXmlBytes = _buildSheetXmlBytes(
      dataset,
      definition,
      targetColumns,
      options,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );

    final entries = <({String name, Uint8List bytes})>[
      (name: '[Content_Types].xml', bytes: utf8.encode(_contentTypesXml)),
      (name: '_rels/.rels', bytes: utf8.encode(_rootRelsXml)),
      (
        name: 'xl/workbook.xml',
        bytes: utf8.encode(_workbookXml(sheetName)),
      ),
      (
        name: 'xl/_rels/workbook.xml.rels',
        bytes: utf8.encode(_workbookRelsXml),
      ),
      (name: 'xl/styles.xml', bytes: utf8.encode(_stylesXml)),
      (name: 'xl/worksheets/sheet1.xml', bytes: sheetXmlBytes),
    ];

    return _buildZip(entries);
  }

  static Uint8List _buildSheetXmlBytes(
    DocumentDataset dataset,
    ExportDefinition definition,
    List<DocumentColumn> targetColumns,
    XlsxExportOptions options, {
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) {
    final builder = BytesBuilder(copy: false);
    final buf = StringBuffer();

    buf.write(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      ' <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      ' <sheetViews><sheetView workbookViewId="0"',
    );
    if (options.isRtl) {
      buf.write(' rightToLeft="1"');
    }
    buf.write('/></sheetViews><sheetData>');

    var rowIndex = 1;
    if (definition.includeHeaders) {
      buf.write('<row r="$rowIndex">');
      for (var c = 0; c < targetColumns.length; c++) {
        _writeInlineStrCell(
          buf,
          c,
          rowIndex,
          targetColumns[c].label,
          styleIndex: 1,
        );
      }
      buf.write('</row>');
      rowIndex++;
    }

    final totalRows = dataset.length;
    for (var r = 0; r < totalRows; r++) {
      if (r % 1000 == 0) {
        cancellationToken?.throwIfCancelled();
        onProgress?.call(
          DocumentProgress(
            phase: DocumentPhase.writing,
            current: r,
            total: totalRows,
            message: 'Writing Excel row ${r + 1} of $totalRows...',
          ),
        );
        if (buf.length > 0) {
          builder.add(utf8.encode(buf.toString()));
          buf.clear();
        }
      }

      final row = dataset[r];
      buf.write('<row r="$rowIndex">');
      for (var c = 0; c < targetColumns.length; c++) {
        final col = targetColumns[c];
        final docVal = row[col.id];
        if (docVal.isNull) continue;
        _writeTypedCell(buf, c, rowIndex, docVal, col.type, definition);
      }
      buf.write('</row>');
      rowIndex++;
    }

    buf.write('</sheetData></worksheet>');
    builder.add(utf8.encode(buf.toString()));
    return builder.takeBytes();
  }

  static void _writeTypedCell(
    StringBuffer buf,
    int colIdx,
    int rowIdx,
    DocumentValue val,
    ColumnType colType,
    ExportDefinition definition,
  ) {
    switch (val) {
      case IntDocumentValue(:final value):
        buf
          ..write('<c r="')
          ..write(_colName(colIdx))
          ..write(rowIdx)
          ..write('" t="n"><v>')
          ..write(value)
          ..write('</v></c>');
      case DecimalDocumentValue(:final value):
        final str = value.toString();
        buf
          ..write('<c r="')
          ..write(_colName(colIdx))
          ..write(rowIdx)
          ..write('" t="n"><v>')
          ..write(str)
          ..write('</v></c>');
      case BoolDocumentValue(:final value):
        buf
          ..write('<c r="')
          ..write(_colName(colIdx))
          ..write(rowIdx)
          ..write('" t="b"><v>')
          ..write(value ? '1' : '0')
          ..write('</v></c>');
      case DateDocumentValue(:final value):
        final iso =
            '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
        _writeInlineStrCell(buf, colIdx, rowIdx, iso);
      case DateTimeDocumentValue(:final value):
        _writeInlineStrCell(buf, colIdx, rowIdx, value.toIso8601String());
      case TextDocumentValue(:final value):
        final safe = definition.protectFormulas
            ? ExportDefinition.sanitizeFormula(value)
            : value;
        _writeInlineStrCell(buf, colIdx, rowIdx, safe);
      case NullDocumentValue():
        break;
    }
  }

  static void _writeInlineStrCell(
    StringBuffer buf,
    int colIdx,
    int rowIdx,
    String text, {
    int? styleIndex,
  }) {
    buf
      ..write('<c r="')
      ..write(_colName(colIdx))
      ..write(rowIdx)
      ..write('"');
    if (styleIndex != null) {
      buf
        ..write(' s="')
        ..write(styleIndex)
        ..write('"');
    }
    buf.write(' t="inlineStr"><is><t xml:space="preserve">');
    _writeXmlEscaped(buf, text);
    buf.write('</t></is></c>');
  }

  static void _writeXmlEscaped(StringBuffer buf, String text) {
    final len = text.length;
    var last = 0;
    for (var i = 0; i < len; i++) {
      final cu = text.codeUnitAt(i);
      String? esc;
      if (cu == 0x26) {
        esc = '&amp;';
      } else if (cu == 0x3C) {
        esc = '&lt;';
      } else if (cu == 0x3E) {
        esc = '&gt;';
      } else if (cu == 0x22) {
        esc = '&quot;';
      } else if (cu == 0x27) {
        esc = '&apos;';
      } else if (cu < 0x20 && cu != 0x09 && cu != 0x0A && cu != 0x0D) {
        esc = '';
      }
      if (esc != null) {
        if (i > last) buf.write(text.substring(last, i));
        buf.write(esc);
        last = i + 1;
      }
    }
    if (last < len) {
      buf.write(last == 0 ? text : text.substring(last));
    }
  }

  static final List<String> _colCache = List<String>.generate(
    64,
    _computeColName,
  );

  static String _colName(int index) =>
      index < _colCache.length ? _colCache[index] : _computeColName(index);

  static String _computeColName(int index) {
    var n = index + 1;
    final chars = <int>[];
    while (n > 0) {
      final rem = (n - 1) % 26;
      chars.add(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return String.fromCharCodes(chars.reversed);
  }

  static String _sanitizeSheetName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[:\\/?*\[\]]'), '_').trim();
    if (cleaned.isEmpty) return 'Sheet1';
    return cleaned.length > 31 ? cleaned.substring(0, 31) : cleaned;
  }

  static Uint8List _buildZip(List<({String name, Uint8List bytes})> entries) {
    final out = BytesBuilder(copy: false);
    final central = BytesBuilder(copy: false);
    var offset = 0;

    for (final entry in entries) {
      final nameBytes = utf8.encode(entry.name);
      final crc = _crc32(entry.bytes);
      final compressed = rawDeflateBytes(entry.bytes);

      // Local file header (30 bytes + name)
      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034B50, Endian.little);
      localHeader.setUint16(4, 20, Endian.little); // version needed
      localHeader.setUint16(6, 0x0800, Endian.little); // UTF-8 flag
      localHeader.setUint16(8, 8, Endian.little); // deflate
      localHeader.setUint32(14, crc, Endian.little);
      localHeader.setUint32(18, compressed.length, Endian.little);
      localHeader.setUint32(22, entry.bytes.length, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);

      out.add(localHeader.buffer.asUint8List());
      out.add(nameBytes);
      out.add(compressed);

      // Central directory header (46 bytes + name)
      final cdHeader = ByteData(46);
      cdHeader.setUint32(0, 0x02014B50, Endian.little);
      cdHeader.setUint16(4, 20, Endian.little);
      cdHeader.setUint16(6, 20, Endian.little);
      cdHeader.setUint16(8, 0x0800, Endian.little);
      cdHeader.setUint16(10, 8, Endian.little);
      cdHeader.setUint32(16, crc, Endian.little);
      cdHeader.setUint32(20, compressed.length, Endian.little);
      cdHeader.setUint32(24, entry.bytes.length, Endian.little);
      cdHeader.setUint16(28, nameBytes.length, Endian.little);
      cdHeader.setUint32(42, offset, Endian.little);

      central.add(cdHeader.buffer.asUint8List());
      central.add(nameBytes);

      offset += 30 + nameBytes.length + compressed.length;
    }

    final centralBytes = central.takeBytes();
    out.add(centralBytes);

    // End of central directory (22 bytes)
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054B50, Endian.little);
    eocd.setUint16(8, entries.length, Endian.little);
    eocd.setUint16(10, entries.length, Endian.little);
    eocd.setUint32(12, centralBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    out.add(eocd.buffer.asUint8List());

    return out.takeBytes();
  }

  static final Uint32List _crcTable = _buildCrcTable();

  static Uint32List _buildCrcTable() {
    final table = Uint32List(256);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[i] = c;
    }
    return table;
  }

  static int _crc32(Uint8List data) {
    var crc = 0xFFFFFFFF;
    for (var i = 0; i < data.length; i++) {
      crc = _crcTable[(crc ^ data[i]) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static const String _contentTypesXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
<Default Extension="xml" ContentType="application/xml"/>
<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
</Types>''';

  static const String _rootRelsXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>''';

  static String _workbookXml(String sheetName) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">',
      )
      ..write('<sheets><sheet name="');
    _writeXmlEscaped(buf, sheetName);
    buf.write('" sheetId="1" r:id="rId1"/></sheets></workbook>');
    return buf.toString();
  }

  static const String _workbookRelsXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>''';

  static const String _stylesXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
<fonts count="2">
<font><sz val="11"/><name val="Calibri"/></font>
<font><b/><sz val="11"/><name val="Calibri"/></font>
</fonts>
<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
<cellXfs count="2">
<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>
</cellXfs>
</styleSheet>''';
}
