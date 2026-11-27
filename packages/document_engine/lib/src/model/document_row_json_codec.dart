import 'dart:convert';

import '../numerics/decimal_number.dart';
import 'document_row.dart';

/// JSON representation used by durable import staging.
class DocumentRowJsonCodec {
  const DocumentRowJsonCodec._();

  static String encode(DocumentRow row) => jsonEncode({
    'index': row.index,
    'cells': row.rawValues.map((key, value) => MapEntry(key, _encode(value))),
  });

  static DocumentRow decode(String json) {
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    final cells = decoded['cells']! as Map<String, dynamic>;
    return DocumentRow.fromRaw(
      index: decoded['index']! as int,
      rawCells: cells.map((key, value) => MapEntry(key, _decode(value))),
    );
  }

  static Object? _encode(Object? value) => switch (value) {
    null || num() || bool() || String() => value,
    DecimalNumber() => {'\$type': 'decimal', 'value': value.toString()},
    DateTime() => {'\$type': 'dateTime', 'value': value.toIso8601String()},
    List() => value.map(_encode).toList(growable: false),
    Map() => value.map((key, item) => MapEntry(key.toString(), _encode(item))),
    _ => value.toString(),
  };

  static Object? _decode(Object? value) {
    if (value is List) return value.map(_decode).toList(growable: false);
    if (value is! Map<String, dynamic>) return value;
    return switch (value['\$type']) {
      'decimal' => DecimalNumber.parse(value['value']! as String),
      'dateTime' => DateTime.parse(value['value']! as String),
      _ => value.map((key, item) => MapEntry(key, _decode(item))),
    };
  }
}
