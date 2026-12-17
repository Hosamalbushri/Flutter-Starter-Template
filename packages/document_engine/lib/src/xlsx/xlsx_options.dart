import 'package:meta/meta.dart';

/// Configuration options for Excel (.xlsx / .xls) document import.
@immutable
class XlsxImportOptions {
  const XlsxImportOptions({
    this.sheetName,
    this.skipEmptyRows = true,
    this.trimText = true,
    this.maxUncompressedBytes = 1024 * 1024 * 1024,
    this.maxSharedStringCharacters = 32 * 1024 * 1024,
    this.maxSharedStringCount = 2000000,
  });

  /// Specific sheet name to read data from.
  /// If `null`, reads the first available sheet in the workbook.
  final String? sheetName;

  /// Whether to skip completely empty rows.
  final bool skipEmptyRows;

  /// Whether to trim whitespace from text cells.
  final bool trimText;

  /// Maximum total expanded ZIP content accepted from an XLSX workbook.
  final int maxUncompressedBytes;

  /// Memory budget for decoded shared strings in the streaming XLSX reader.
  final int maxSharedStringCharacters;

  /// Maximum shared string entries retained for XLSX cell lookup.
  final int maxSharedStringCount;
}

/// Configuration options for Excel (.xlsx) document export.
@immutable
class XlsxExportOptions {
  const XlsxExportOptions({
    this.defaultSheetName = 'Sheet1',
    this.isRtl = false,
    this.sanitizeFormulaInjection = true,
  });

  /// Default sheet name to use when not specified in .
  final String defaultSheetName;

  /// Whether the sheet view direction should be Right-to-Left (for Arabic/Hebrew).
  final bool isRtl;

  /// Whether to neutralize spreadsheet formula injection by prepending '\''.
  final bool sanitizeFormulaInjection;
}
