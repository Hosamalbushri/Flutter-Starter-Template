import 'package:meta/meta.dart';

import '../csv/csv_options.dart';
import '../json/json_options.dart';
import '../pdf/pdf_options.dart';
import '../print/thermal/thermal_models.dart';
import '../xlsx/xlsx_options.dart';

/// Unified, serializable user settings covering all configurable options in
/// `document_engine` (PDF layout, fonts, header/footer, CSV/XLSX/JSON export,
/// and thermal printing).
@immutable
class DocumentEngineSettings {
  /// Creates a [DocumentEngineSettings].
  const DocumentEngineSettings({
    this.headerRightText,
    this.headerCenterText,
    this.headerCenterLogoBase64,
    this.headerLeftText,
    this.footerText,
    this.repeatHeaderOnAllPages = true,
    this.repeatTableHeaderOnAllPages = true,
    this.fontFamily = 'tradi',
    this.titleFontSize = 18.0,
    this.subtitleFontSize = 11.0,
    this.headerFontSize = 10.0,
    this.bodyFontSize = 9.0,
    this.footerFontSize = 8.0,
    this.pageSize = PdfPageSize.a4,
    this.orientation = PdfOrientation.portrait,
    this.layoutStyle = ReportLayoutStyle.standardTable,
    this.margin = 32.0,
    this.includePageNumbers = true,
    this.includeTimestamp = true,
    this.showGridLines = true,
    this.stripedRows = false,
    this.csvFieldDelimiter = ',',
    this.csvAddUtf8Bom = false,
    this.xlsxDefaultSheetName = 'Sheet1',
    this.jsonPrettyPrint = true,
    this.thermalPaperWidth = ThermalPaperWidth.mm80,
  });

  /// Deserializes [DocumentEngineSettings] from a JSON map.
  factory DocumentEngineSettings.fromJson(Map<String, Object?> json) {
    return DocumentEngineSettings(
      headerRightText: json['headerRightText'] as String?,
      headerCenterText: json['headerCenterText'] as String?,
      headerCenterLogoBase64: json['headerCenterLogoBase64'] as String?,
      headerLeftText: json['headerLeftText'] as String?,
      footerText: json['footerText'] as String?,
      repeatHeaderOnAllPages: json['repeatHeaderOnAllPages'] as bool? ?? true,
      repeatTableHeaderOnAllPages:
          json['repeatTableHeaderOnAllPages'] as bool? ?? true,
      fontFamily: json['fontFamily'] as String? ?? 'tradi',
      titleFontSize: (json['titleFontSize'] as num?)?.toDouble() ?? 18.0,
      subtitleFontSize: (json['subtitleFontSize'] as num?)?.toDouble() ?? 11.0,
      headerFontSize: (json['headerFontSize'] as num?)?.toDouble() ?? 10.0,
      bodyFontSize: (json['bodyFontSize'] as num?)?.toDouble() ?? 9.0,
      footerFontSize: (json['footerFontSize'] as num?)?.toDouble() ?? 8.0,
      pageSize: _parsePageSize(json['pageSize'] as String?),
      orientation: _parseOrientation(json['orientation'] as String?),
      layoutStyle: _parseLayoutStyle(json['layoutStyle'] as String?),
      margin: (json['margin'] as num?)?.toDouble() ?? 32.0,
      includePageNumbers: json['includePageNumbers'] as bool? ?? true,
      includeTimestamp: json['includeTimestamp'] as bool? ?? true,
      showGridLines: json['showGridLines'] as bool? ?? true,
      stripedRows: json['stripedRows'] as bool? ?? false,
      csvFieldDelimiter: json['csvFieldDelimiter'] as String? ?? ',',
      csvAddUtf8Bom: json['csvAddUtf8Bom'] as bool? ?? false,
      xlsxDefaultSheetName: json['xlsxDefaultSheetName'] as String? ?? 'Sheet1',
      jsonPrettyPrint: json['jsonPrettyPrint'] as bool? ?? true,
      thermalPaperWidth: _parseThermalWidth(
        json['thermalPaperWidth'] as String?,
      ),
    );
  }

  final String? headerRightText;
  final String? headerCenterText;
  final String? headerCenterLogoBase64;
  final String? headerLeftText;
  final String? footerText;
  final bool repeatHeaderOnAllPages;
  final bool repeatTableHeaderOnAllPages;
  final String fontFamily;
  final double titleFontSize;
  final double subtitleFontSize;
  final double headerFontSize;
  final double bodyFontSize;
  final double footerFontSize;
  final PdfPageSize pageSize;
  final PdfOrientation orientation;
  final ReportLayoutStyle layoutStyle;
  final double margin;
  final bool includePageNumbers;
  final bool includeTimestamp;
  final bool showGridLines;
  final bool stripedRows;
  final String csvFieldDelimiter;
  final bool csvAddUtf8Bom;
  final String xlsxDefaultSheetName;
  final bool jsonPrettyPrint;
  final ThermalPaperWidth thermalPaperWidth;

  /// Applies these settings onto [base] [PdfReportOptions].
  PdfReportOptions applyToPdfOptions(PdfReportOptions base) => base.copyWith(
    headerRightText: headerRightText,
    headerCenterText: headerCenterText,
    headerCenterLogoBase64: headerCenterLogoBase64,
    headerLeftText: headerLeftText,
    footerText: footerText,
    repeatHeaderOnAllPages: repeatHeaderOnAllPages,
    repeatTableHeaderOnAllPages: repeatTableHeaderOnAllPages,
    fontFamily: fontFamily,
    titleFontSize: titleFontSize,
    subtitleFontSize: subtitleFontSize,
    headerFontSize: headerFontSize,
    bodyFontSize: bodyFontSize,
    footerFontSize: footerFontSize,
    pageSize: pageSize,
    orientation: orientation,
    layoutStyle: layoutStyle,
    margin: margin,
    includePageNumbers: includePageNumbers,
    includeTimestamp: includeTimestamp,
    showGridLines: showGridLines,
    stripedRows: stripedRows,
  );

  /// Converts CSV-related settings into [CsvExportOptions].
  CsvExportOptions toCsvExportOptions() => CsvExportOptions(
    fieldDelimiter: csvFieldDelimiter,
    addUtf8Bom: csvAddUtf8Bom,
  );

  /// Converts Excel-related settings into [XlsxExportOptions].
  XlsxExportOptions toXlsxExportOptions({bool isRtl = false}) =>
      XlsxExportOptions(
        defaultSheetName: xlsxDefaultSheetName.trim().isEmpty
            ? 'Sheet1'
            : xlsxDefaultSheetName.trim(),
        isRtl: isRtl,
      );

  /// Converts JSON-related settings into [JsonExportOptions].
  JsonExportOptions toJsonExportOptions() =>
      JsonExportOptions(prettyPrint: jsonPrettyPrint);

  /// Serializes this [DocumentEngineSettings] into a JSON map.
  Map<String, Object?> toJson() => <String, Object?>{
    'headerRightText': headerRightText,
    'headerCenterText': headerCenterText,
    'headerCenterLogoBase64': headerCenterLogoBase64,
    'headerLeftText': headerLeftText,
    'footerText': footerText,
    'repeatHeaderOnAllPages': repeatHeaderOnAllPages,
    'repeatTableHeaderOnAllPages': repeatTableHeaderOnAllPages,
    'fontFamily': fontFamily,
    'titleFontSize': titleFontSize,
    'subtitleFontSize': subtitleFontSize,
    'headerFontSize': headerFontSize,
    'bodyFontSize': bodyFontSize,
    'footerFontSize': footerFontSize,
    'pageSize': pageSize.name,
    'orientation': orientation.name,
    'layoutStyle': layoutStyle.name,
    'margin': margin,
    'includePageNumbers': includePageNumbers,
    'includeTimestamp': includeTimestamp,
    'showGridLines': showGridLines,
    'stripedRows': stripedRows,
    'csvFieldDelimiter': csvFieldDelimiter,
    'csvAddUtf8Bom': csvAddUtf8Bom,
    'xlsxDefaultSheetName': xlsxDefaultSheetName,
    'jsonPrettyPrint': jsonPrettyPrint,
    'thermalPaperWidth': thermalPaperWidth.name,
  };

  static PdfPageSize _parsePageSize(String? value) {
    for (final entry in PdfPageSize.values) {
      if (entry.name == value) return entry;
    }
    return PdfPageSize.a4;
  }

  static PdfOrientation _parseOrientation(String? value) {
    for (final entry in PdfOrientation.values) {
      if (entry.name == value) return entry;
    }
    return PdfOrientation.portrait;
  }

  static ReportLayoutStyle _parseLayoutStyle(String? value) {
    for (final entry in ReportLayoutStyle.values) {
      if (entry.name == value) return entry;
    }
    return ReportLayoutStyle.standardTable;
  }

  static ThermalPaperWidth _parseThermalWidth(String? value) {
    for (final entry in ThermalPaperWidth.values) {
      if (entry.name == value) return entry;
    }
    return ThermalPaperWidth.mm80;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DocumentEngineSettings &&
            runtimeType == other.runtimeType &&
            headerRightText == other.headerRightText &&
            headerCenterText == other.headerCenterText &&
            headerCenterLogoBase64 == other.headerCenterLogoBase64 &&
            headerLeftText == other.headerLeftText &&
            footerText == other.footerText &&
            repeatHeaderOnAllPages == other.repeatHeaderOnAllPages &&
            repeatTableHeaderOnAllPages == other.repeatTableHeaderOnAllPages &&
            fontFamily == other.fontFamily &&
            titleFontSize == other.titleFontSize &&
            subtitleFontSize == other.subtitleFontSize &&
            headerFontSize == other.headerFontSize &&
            bodyFontSize == other.bodyFontSize &&
            footerFontSize == other.footerFontSize &&
            pageSize == other.pageSize &&
            orientation == other.orientation &&
            layoutStyle == other.layoutStyle &&
            margin == other.margin &&
            includePageNumbers == other.includePageNumbers &&
            includeTimestamp == other.includeTimestamp &&
            showGridLines == other.showGridLines &&
            stripedRows == other.stripedRows &&
            csvFieldDelimiter == other.csvFieldDelimiter &&
            csvAddUtf8Bom == other.csvAddUtf8Bom &&
            xlsxDefaultSheetName == other.xlsxDefaultSheetName &&
            jsonPrettyPrint == other.jsonPrettyPrint &&
            thermalPaperWidth == other.thermalPaperWidth;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    headerRightText,
    headerCenterText,
    headerCenterLogoBase64,
    headerLeftText,
    footerText,
    repeatHeaderOnAllPages,
    repeatTableHeaderOnAllPages,
    fontFamily,
    titleFontSize,
    subtitleFontSize,
    headerFontSize,
    bodyFontSize,
    footerFontSize,
    pageSize,
    orientation,
    layoutStyle,
    margin,
    includePageNumbers,
    includeTimestamp,
    showGridLines,
    stripedRows,
    csvFieldDelimiter,
    csvAddUtf8Bom,
    xlsxDefaultSheetName,
    jsonPrettyPrint,
    thermalPaperWidth,
  ]);
}
