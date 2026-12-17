import 'dart:async';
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

/// High-speed O(1) duplicate tracker backed by a compact open-addressed 64-bit
/// hash table (`Uint64List`) per namespace (`0 -> 1` sentinel).
///
/// Handles 500K–1M+ keys in ~8–16 MB of RAM with zero per-row disk I/O.
class FileStreamingDuplicateTracker implements StreamingDuplicateTracker {
  FileStreamingDuplicateTracker._();

  static Future<FileStreamingDuplicateTracker> create() async =>
      FileStreamingDuplicateTracker._();

  final Map<String, _Compact64HashSet> _setsByNamespace = {};
  bool _closed = false;

  @override
  bool contains(String namespace, String value) {
    if (_closed) return false;
    final set = _setsByNamespace[namespace];
    if (set == null) return false;
    return set.contains(_hash64(value));
  }

  @override
  void add(String namespace, String value) {
    if (_closed) return;
    final set = _setsByNamespace.putIfAbsent(namespace, _Compact64HashSet.new);
    set.add(_hash64(value));
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _setsByNamespace.clear();
  }

  /// Dual 32-bit FNV-1a combined into a 64-bit hash (`0` mapped to `1`).
  static int _hash64(String value) {
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (var i = 0; i < value.length; i++) {
      final c = value.codeUnitAt(i);
      h1 = ((h1 ^ c) * 0x01000193) & 0xFFFFFFFF;
      h2 = ((h2 ^ (c + 31)) * 0x01000193) & 0xFFFFFFFF;
    }
    final combined = (h1 << 32) | h2;
    return combined == 0 ? 1 : combined;
  }
}

class _Compact64HashSet {
  _Compact64HashSet({int initialCapacity = 4096})
    : _table = Uint64List(initialCapacity);

  Uint64List _table;
  int _size = 0;

  bool contains(int hash) {
    final mask = _table.length - 1;
    var idx = hash & mask;
    while (true) {
      final slot = _table[idx];
      if (slot == 0) return false;
      if (slot == hash) return true;
      idx = (idx + 1) & mask;
    }
  }

  void add(int hash) {
    if ((_size + 1) * 10 >= _table.length * 7) {
      _rehash(_table.length << 1);
    }
    final mask = _table.length - 1;
    var idx = hash & mask;
    while (true) {
      final slot = _table[idx];
      if (slot == 0) {
        _table[idx] = hash;
        _size++;
        return;
      }
      if (slot == hash) return;
      idx = (idx + 1) & mask;
    }
  }

  void _rehash(int nextCapacity) {
    final old = _table;
    _table = Uint64List(nextCapacity);
    final mask = nextCapacity - 1;
    for (var i = 0; i < old.length; i++) {
      final h = old[i];
      if (h == 0) continue;
      var idx = h & mask;
      while (_table[idx] != 0) {
        idx = (idx + 1) & mask;
      }
      _table[idx] = h;
    }
  }
}
