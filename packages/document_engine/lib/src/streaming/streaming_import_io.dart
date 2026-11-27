import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../model/document_row.dart';
import '../model/document_value.dart';
import '../numerics/decimal_number.dart';
import 'streaming_import_models.dart';
import 'streaming_import_staging.dart';

/// Re-openable file source. No complete encoded copy is retained in Dart.
class FileStreamingImportSource implements StreamingImportSource {
  const FileStreamingImportSource(this.path, {this.chunkSize = 64 * 1024});

  final String path;
  final int chunkSize;

  @override
  int? get byteLength => File(path).lengthSync();

  @override
  String get filePath => path;

  @override
  Stream<List<int>> openRead() => File(path).openRead();
}

/// NDJSON staging files. Only one encoded line and one decoded row are live.
class FileStreamingImportStagingStore implements StreamingImportStagingStore {
  FileStreamingImportStagingStore._(this.directory);

  static Future<FileStreamingImportStagingStore> create() async {
    final directory = await Directory.systemTemp.createTemp(
      'document_import_stage_',
    );
    return FileStreamingImportStagingStore._(directory);
  }

  final Directory directory;
  late final File _parsedFile;
  late final File _validatedFile;
  IOSink? _parsedSink;
  IOSink? _validatedSink;
  int _parsedPendingBytes = 0;
  int _validatedPendingBytes = 0;

  String get stagingPath => directory.path;

  @override
  Future<void> initialize() async {
    _parsedFile = File('${directory.path}/parsed.ndjson');
    _validatedFile = File('${directory.path}/validated.ndjson');
    _parsedSink = _parsedFile.openWrite();
    _validatedSink = _validatedFile.openWrite();
  }

  @override
  Future<void> addParsed(RawImportRow row) async {
    final line =
        '${jsonEncode({
          'row': row.rowNumber,
          'values': _jsonSafeMap(row.values),
        })}\n';
    _parsedSink!.write(line);
    _parsedPendingBytes += utf8.encode(line).length;
    if (_parsedPendingBytes >= 64 * 1024) {
      await _parsedSink!.flush();
      _parsedPendingBytes = 0;
    }
  }

  @override
  Future<void> finishParsed() async {
    await _parsedSink?.flush();
    await _parsedSink?.close();
    _parsedSink = null;
  }

  @override
  Stream<RawImportRow> readParsed() => _parsedFile
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .where((line) => line.isNotEmpty)
      .map((line) {
        final decoded = jsonDecode(line) as Map<String, dynamic>;
        return RawImportRow(
          rowNumber: decoded['row']! as int,
          values: Map<String, Object?>.from(
            decoded['values']! as Map<String, dynamic>,
          ),
        );
      });

  @override
  Future<void> addValidated(DocumentRow row) async {
    final line =
        '${jsonEncode({
          'index': row.index,
          'cells': row.cells.map(
            (key, value) => MapEntry(key, _encodeValue(value)),
          ),
        })}\n';
    _validatedSink!.write(line);
    _validatedPendingBytes += utf8.encode(line).length;
    if (_validatedPendingBytes >= 64 * 1024) {
      await _validatedSink!.flush();
      _validatedPendingBytes = 0;
    }
  }

  @override
  Future<void> finishValidated() async {
    await _validatedSink?.flush();
    await _validatedSink?.close();
    _validatedSink = null;
  }

  @override
  Stream<DocumentRow> readValidated() => _validatedFile
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .where((line) => line.isNotEmpty)
      .map((line) {
        final decoded = jsonDecode(line) as Map<String, dynamic>;
        final encodedCells = decoded['cells']! as Map<String, dynamic>;
        return DocumentRow(
          index: decoded['index']! as int,
          cells: encodedCells.map(
            (key, value) => MapEntry(
              key,
              _decodeValue(value! as Map<String, dynamic>),
            ),
          ),
        );
      });

  @override
  Future<void> cleanup() async {
    await _parsedSink?.close();
    await _validatedSink?.close();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }

  static Map<String, Object?> _jsonSafeMap(Map<String, Object?> values) =>
      values.map((key, value) => MapEntry(key, _jsonSafe(value)));

  static Object? _jsonSafe(Object? value) => switch (value) {
    null || num() || bool() || String() => value,
    DateTime() => {'__dateTime': value.toIso8601String()},
    List() => value.map(_jsonSafe).toList(growable: false),
    Map() => value.map(
      (key, item) => MapEntry(key.toString(), _jsonSafe(item)),
    ),
    _ => value.toString(),
  };

  static Map<String, Object?> _encodeValue(DocumentValue value) => {
    'type': value.type.name,
    'value': switch (value) {
      NullDocumentValue() => null,
      DecimalDocumentValue(:final value) => value.toString(),
      DateDocumentValue(:final value) ||
      DateTimeDocumentValue(:final value) => value.toIso8601String(),
      _ => value.raw,
    },
  };

  static DocumentValue _decodeValue(Map<String, dynamic> encoded) {
    final type = ColumnType.values.byName(encoded['type']! as String);
    final value = encoded['value'];
    if (value == null) return NullDocumentValue(type);
    return switch (type) {
      ColumnType.text => TextDocumentValue(value as String),
      ColumnType.integer => IntDocumentValue(value as int),
      ColumnType.decimal => DecimalDocumentValue(
        DecimalNumber.parse(value as String),
      ),
      ColumnType.date => DateDocumentValue(DateTime.parse(value as String)),
      ColumnType.dateTime => DateTimeDocumentValue(
        DateTime.parse(value as String),
      ),
      ColumnType.boolean => BoolDocumentValue(value: value as bool),
    };
  }
}

/// Exact disk-backed tracker accelerated by a fixed-size Bloom filter.
/// False positives only trigger a disk scan; exact values decide duplicates.
class FileStreamingDuplicateTracker implements StreamingDuplicateTracker {
  FileStreamingDuplicateTracker._(this._directory, this._file, this._writer);

  static Future<FileStreamingDuplicateTracker> create() async {
    final directory = await Directory.systemTemp.createTemp(
      'document_import_duplicates_',
    );
    final file = File('${directory.path}/keys.ndjson');
    return FileStreamingDuplicateTracker._(
      directory,
      file,
      file.openSync(mode: FileMode.write),
    );
  }

  static const int _bitCount = 1 << 24;
  static const int _recentLimit = 10000;
  final Directory _directory;
  final File _file;
  final RandomAccessFile _writer;
  final Uint8List _bits = Uint8List(_bitCount >> 3);
  final LinkedHashSet<String> _recent = LinkedHashSet<String>();
  final BytesBuilder _pending = BytesBuilder(copy: false);
  bool _closed = false;

  @override
  bool contains(String namespace, String value) {
    final key = '$namespace\u0000$value';
    if (_recent.contains(key)) return true;
    final (first, second) = _hashes(key);
    if (!_hasBit(first) || !_hasBit(second)) return false;

    _flushPending();
    return _containsEncodedLine(base64Encode(utf8.encode(key)));
  }

  @override
  void add(String namespace, String value) {
    final key = '$namespace\u0000$value';
    final (first, second) = _hashes(key);
    _setBit(first);
    _setBit(second);
    _recent.add(key);
    if (_recent.length > _recentLimit) _recent.remove(_recent.first);
    final line = '${base64Encode(utf8.encode(key))}\n';
    _pending.add(utf8.encode(line));
    if (_pending.length >= 64 * 1024) _flushPending();
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _flushPending();
    _writer.closeSync();
    if (_directory.existsSync()) {
      _directory.deleteSync(recursive: true);
    }
  }

  void _flushPending() {
    if (_pending.length == 0) return;
    _writer.writeFromSync(_pending.takeBytes());
    _writer.flushSync();
  }

  bool _containsEncodedLine(String target) {
    final reader = _file.openSync();
    final buffer = Uint8List(64 * 1024);
    final line = StringBuffer();
    try {
      while (true) {
        final count = reader.readIntoSync(buffer);
        if (count == 0) break;
        for (var index = 0; index < count; index++) {
          final byte = buffer[index];
          if (byte == 10) {
            if (line.toString() == target) return true;
            line.clear();
          } else {
            line.writeCharCode(byte);
          }
        }
      }
      return line.isNotEmpty && line.toString() == target;
    } finally {
      reader.closeSync();
    }
  }

  (int, int) _hashes(String value) {
    var first = 0x811c9dc5;
    var second = 0x9e3779b9;
    for (final byte in utf8.encode(value)) {
      first = ((first ^ byte) * 0x01000193) & 0x7FFFFFFF;
      second = ((second ^ (byte + 31)) * 0x01000193) & 0x7FFFFFFF;
    }
    return (first % _bitCount, second % _bitCount);
  }

  bool _hasBit(int index) => (_bits[index >> 3] & (1 << (index & 7))) != 0;

  void _setBit(int index) => _bits[index >> 3] |= 1 << (index & 7);
}
