import 'package:meta/meta.dart';

import '../model/document_metadata.dart';

/// Configuration options for document data export.
@immutable
class ExportDefinition {
  const ExportDefinition({
    this.columns,
    this.includeHeaders = true,
    this.sheetName = 'Sheet1',
    this.protectFormulas = true,
    this.metadata,
    this.dateFormat,
    this.numberFormat,
  });

  /// Specific column IDs to export, in desired order. If `null`, all visible columns in schema are exported.
  final List<String>? columns;

  /// Whether to include header row with column labels.
  final bool includeHeaders;

  /// Sheet or table name (relevant for XLSX).
  final String sheetName;

  /// Whether to neutralize spreadsheet formula injection (cells starting with =, +, -, @, \t, \r).
  final bool protectFormulas;

  /// Document metadata.
  final DocumentMetadata? metadata;

  /// Date formatting pattern override.
  final String? dateFormat;

  /// Number formatting pattern override.
  final String? numberFormat;

  ExportDefinition copyWith({
    List<String>? columns,
    bool? includeHeaders,
    String? sheetName,
    bool? protectFormulas,
    DocumentMetadata? metadata,
    String? dateFormat,
    String? numberFormat,
  }) => ExportDefinition(
    columns: columns ?? this.columns,
    includeHeaders: includeHeaders ?? this.includeHeaders,
    sheetName: sheetName ?? this.sheetName,
    protectFormulas: protectFormulas ?? this.protectFormulas,
    metadata: metadata ?? this.metadata,
    dateFormat: dateFormat ?? this.dateFormat,
    numberFormat: numberFormat ?? this.numberFormat,
  );

  /// Sanitizes string value against formula injection attacks when [protectFormulas] is true.
  static String sanitizeFormula(String value) {
    final len = value.length;
    if (len == 0) return value;
    var i = 0;
    while (i < len) {
      final cu = value.codeUnitAt(i);
      if (cu == 0x20 || cu == 0x0A || cu == 0x0B || cu == 0x0C) {
        i++;
        continue;
      }
      if (cu == 0x09 || cu == 0x0D) {
        // Leading tab or carriage return triggers formula injection guard.
        return "'$value";
      }
      if (cu == 0x3D || cu == 0x2B || cu == 0x2D || cu == 0x40) {
        // '=', '+', '-', '@'
        return "'$value";
      }
      return value;
    }
    return value;
  }
}
