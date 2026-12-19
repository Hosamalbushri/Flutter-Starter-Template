import 'package:meta/meta.dart';

import '../failure/document_failure.dart';
import '../model/document_column.dart';
import '../model/document_definition.dart';
import '../model/document_value.dart';

/// Configuration driving the tabular data import process.
@immutable
class ImportDefinition {
  const ImportDefinition({
    required this.targetDefinition,
    this.columnMappings = const {},
    this.skipHeaderRows = 1,
    this.maxRows = defaultMaxRows,
    this.maxFileBytes = defaultMaxFileBytes,
    this.maxRecordCharacters = defaultMaxRecordCharacters,
    this.allowPartial = false,
    this.strictTypes = false,
    this.dateFormats = const [
      'yyyy-MM-dd',
      'yyyy/MM/dd',
      'dd/MM/yyyy',
      'MM/dd/yyyy',
    ],
  });

  /// Conservative default that prevents adapters from decoding arbitrarily
  /// large in-memory inputs.
  static const int defaultMaxFileBytes = 10 * 1024 * 1024;

  /// Default ceiling preventing a compact input from expanding into an
  /// unbounded number of row maps and validation objects.
  static const int defaultMaxRows = 100000;

  /// Maximum decoded characters in one row or JSON object.
  static const int defaultMaxRecordCharacters = 1024 * 1024;

  /// Target schema that rows will be mapped and validated against.
  final DocumentDefinition targetDefinition;

  /// Mapping from input file header/index string to [targetDefinition] column id.
  final Map<String, String> columnMappings;

  /// Number of header rows to skip before data rows begin (default 1).
  final int skipHeaderRows;

  /// Maximum number of data rows to process (null for unlimited).
  final int? maxRows;

  /// Maximum accepted encoded input size. Set to `null` only when the caller
  /// provides an equivalent bounded streaming or storage layer.
  final int? maxFileBytes;

  /// Maximum decoded characters retained for one source record.
  final int? maxRecordCharacters;

  /// Whether to allow importing valid rows even if some rows fail validation.
  final bool allowPartial;

  /// If true, type mismatches fail immediately without fallback coercion.
  final bool strictTypes;

  /// Supported date format patterns to attempt when parsing strings.
  final List<String> dateFormats;

  /// Parses a source value using this import's strictness and date settings.
  DocumentValue parseValue(DocumentColumn column, Object? raw) {
    if (raw == null || raw is DocumentValue && raw.isNull) {
      return column.parseValue(raw);
    }
    if (strictTypes && column.type == ColumnType.integer) {
      if (raw is double && raw % 1 != 0 ||
          raw is String && !RegExp(r'^[+-]?\d+$').hasMatch(raw.trim())) {
        throw FormatException(
          'Cannot parse "${raw.toString().trim()}" as strict integer for "${column.id}"',
        );
      }
    }
    if (strictTypes && column.type == ColumnType.boolean) {
      final value = raw.toString().trim().toLowerCase();
      if (value != 'true' && value != 'false' && value != '1' && value != '0') {
        throw FormatException(
          'Cannot parse "$value" as strict boolean for "${column.id}"',
        );
      }
    }
    if (column.type != ColumnType.date && column.type != ColumnType.dateTime) {
      return column.parseValue(raw);
    }
    if (raw is DateTime) return column.parseValue(raw);
    final value = raw.toString().trim();
    final parsed = DateTime.tryParse(value) ?? _parseConfiguredDate(value);
    if (parsed == null) {
      throw FormatException(
        'Cannot parse "$value" using configured date formats for "${column.id}"',
      );
    }
    return column.type == ColumnType.date
        ? DateDocumentValue(parsed)
        : DateTimeDocumentValue(parsed);
  }

  DateTime? _parseConfiguredDate(String value) {
    for (final pattern in dateFormats) {
      final tokens = RegExp('yyyy|yy|MM|dd|HH|hh|mm|ss|M|d|H|h|m|s');
      final groups = <String>[];
      final expression = StringBuffer('^');
      var offset = 0;
      for (final match in tokens.allMatches(pattern)) {
        expression.write(RegExp.escape(pattern.substring(offset, match.start)));
        final token = match.group(0)!;
        expression.write(switch (token) {
          'yyyy' => r'(\d{4})',
          'yy' || 'MM' || 'dd' || 'HH' || 'hh' || 'mm' || 'ss' => r'(\d{2})',
          _ => r'(\d{1,2})',
        });
        groups.add(token);
        offset = match.end;
      }
      expression
        ..write(RegExp.escape(pattern.substring(offset)))
        ..write(r'$');
      final match = RegExp(expression.toString()).firstMatch(value);
      if (match == null ||
          !groups.any((token) => token == 'yyyy' || token == 'yy') ||
          !groups.any((token) => token == 'M' || token == 'MM') ||
          !groups.any((token) => token == 'd' || token == 'dd')) {
        continue;
      }
      var year = 0;
      var month = 1;
      var day = 1;
      var hour = 0;
      var minute = 0;
      var second = 0;
      for (var index = 0; index < groups.length; index++) {
        final number = int.parse(match.group(index + 1)!);
        switch (groups[index]) {
          case 'yyyy':
            year = number;
          case 'yy':
            year = number >= 70 ? 1900 + number : 2000 + number;
          case 'M':
          case 'MM':
            month = number;
          case 'd':
          case 'dd':
            day = number;
          case 'H':
          case 'HH':
          case 'h':
          case 'hh':
            hour = number;
          case 'm':
          case 'mm':
            minute = number;
          case 's':
          case 'ss':
            second = number;
        }
      }
      final parsed = DateTime(year, month, day, hour, minute, second);
      if (parsed.year == year &&
          parsed.month == month &&
          parsed.day == day &&
          parsed.hour == hour &&
          parsed.minute == minute &&
          parsed.second == second) {
        return parsed;
      }
    }
    return null;
  }

  /// Rejects input before an adapter allocates decoded text/workbook objects.
  void validateFileSize(int byteLength) {
    final limit = maxFileBytes;
    if (limit != null && byteLength > limit) {
      throw DocumentValidationFailure(
        'Document is too large ($byteLength bytes); maximum is $limit bytes.',
      );
    }
  }

  /// Rejects a decoded record that exceeds the configured character limit.
  void validateRecordSize(int characterCount) {
    final limit = maxRecordCharacters;
    if (limit != null && characterCount > limit) {
      throw DocumentValidationFailure(
        'Document record is too large ($characterCount characters); '
        'maximum is $limit.',
      );
    }
  }

  /// Resolves the target column ID for a given source header name.
  String? resolveTargetColumnId(String sourceHeader) {
    if (columnMappings.containsKey(sourceHeader)) {
      final mappedId = columnMappings[sourceHeader];
      return targetDefinition.columns.any(
            (column) => column.id == mappedId && column.isImportable,
          )
          ? mappedId
          : null;
    }
    final trimmed = sourceHeader.trim().toLowerCase();
    for (final col in targetDefinition.columns) {
      if (!col.isImportable) continue;
      if (col.id.toLowerCase() == trimmed ||
          col.label.toLowerCase() == trimmed) {
        return col.id;
      }
      for (final alias in col.supportedAliases) {
        if (alias.trim().toLowerCase() == trimmed) {
          return col.id;
        }
      }
    }
    return null;
  }

  ImportDefinition copyWith({
    DocumentDefinition? targetDefinition,
    Map<String, String>? columnMappings,
    int? skipHeaderRows,
    int? maxRows,
    int? maxFileBytes,
    int? maxRecordCharacters,
    bool? allowPartial,
    bool? strictTypes,
    List<String>? dateFormats,
  }) => ImportDefinition(
    targetDefinition: targetDefinition ?? this.targetDefinition,
    columnMappings: columnMappings ?? this.columnMappings,
    skipHeaderRows: skipHeaderRows ?? this.skipHeaderRows,
    maxRows: maxRows ?? this.maxRows,
    maxFileBytes: maxFileBytes ?? this.maxFileBytes,
    maxRecordCharacters: maxRecordCharacters ?? this.maxRecordCharacters,
    allowPartial: allowPartial ?? this.allowPartial,
    strictTypes: strictTypes ?? this.strictTypes,
    dateFormats: dateFormats ?? this.dateFormats,
  );
}
