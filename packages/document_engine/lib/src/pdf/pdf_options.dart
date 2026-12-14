import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_print_settings.dart';

/// Standard paper sizes supported for PDF reports.
enum PdfPageSize {
  a4,
  a5,
  letter,
}

/// Paper orientation for PDF document layout.
enum PdfOrientation {
  portrait,
  landscape,
}

/// Visual layout template for rendered PDF reports.
enum ReportLayoutStyle {
  /// Balanced multi-column table with comfortable padding.
  standardTable,

  /// Dense table with tighter padding and smaller text for large datasets.
  compactTable,

  /// Card-per-record layout displaying each column as a labeled field.
  detailedCards,
}

/// Layout and styling configuration options for PDF report rendering.
@immutable
class PdfReportOptions {
  const PdfReportOptions({
    this.pageSize = PdfPageSize.a4,
    this.orientation = PdfOrientation.portrait,
    this.layoutStyle = ReportLayoutStyle.standardTable,
    this.margin = 32.0,
    this.includePageNumbers = true,
    this.includeTimestamp = true,
    this.baseFont,
    this.boldFont,
    this.baseFontBytes,
    this.boldFontBytes,
    this.titleFontSize = 18.0,
    this.subtitleFontSize = 11.0,
    this.headerFontSize = 10.0,
    this.bodyFontSize = 9.0,
    this.footerFontSize = 8.0,
    this.cellPadding = 6.0,
    this.showGridLines = true,
    this.stripedRows = false,
    this.maxPages = 500,
    this.tableChunkSize = 500,
    this.primaryColor = const PdfColor.fromInt(0xFF1E88E5),
    this.headerBackgroundColor = const PdfColor.fromInt(0xFFF5F5F5),
    this.subtotalBackgroundColor = const PdfColor.fromInt(0xFFFAFAFA),
    this.stripedRowColor = const PdfColor.fromInt(0xFFF9FAFB),
    this.headerRightText,
    this.headerCenterText,
    this.headerCenterLogoBase64,
    this.headerLeftText,
    this.footerText,
    this.repeatHeaderOnAllPages = true,
    this.repeatTableHeaderOnAllPages = true,
    this.fontFamily = 'tradi',
  });

  /// Standard paper dimension.
  final PdfPageSize pageSize;

  /// Page orientation (portrait or landscape).
  final PdfOrientation orientation;

  /// Visual layout template used by the PDF report renderer.
  final ReportLayoutStyle layoutStyle;

  /// Outer page margin in PDF points.
  final double margin;

  /// Whether to render running page numbers in the footer ('Page X of Y').
  final bool includePageNumbers;

  /// Whether to render generation timestamp in the footer.
  final bool includeTimestamp;

  /// Custom regular Unicode/Arabic font.
  ///
  /// When omitted, the bundled offline DejaVu Sans font is used.
  final pw.Font? baseFont;

  /// Custom bold Unicode/Arabic font.
  ///
  /// When omitted, the bundled offline DejaVu Sans Bold font is used.
  final pw.Font? boldFont;

  /// Isolate-sendable raw TTF/OTF bytes for the regular font.
  ///
  /// Prefer passing bytes over [baseFont] so PDF generation can still execute
  /// inside a background Isolate without blocking the UI thread.
  final Uint8List? baseFontBytes;

  /// Isolate-sendable raw TTF/OTF bytes for the bold font.
  final Uint8List? boldFontBytes;

  /// Font size for the report title in the page header.
  final double titleFontSize;

  /// Font size for the report subtitle in the page header.
  final double subtitleFontSize;

  /// Font size for table column headers.
  final double headerFontSize;

  /// Font size for body cells and card values.
  final double bodyFontSize;

  /// Font size for footer timestamp and page numbers.
  final double footerFontSize;

  /// Horizontal/vertical padding inside table cells.
  final double cellPadding;

  /// Whether to draw borders around table cells.
  final bool showGridLines;

  /// Whether to alternate row background colors in table layouts.
  final bool stripedRows;

  /// Maximum number of pages allowed in a generated PDF document.
  final int maxPages;

  /// Number of data rows per `pw.Table` chunk to avoid quadratic layout slowdowns
  /// on large datasets.
  final int tableChunkSize;

  /// Primary accent color for title and dividers.
  final PdfColor primaryColor;

  /// Background color for table column headers.
  final PdfColor headerBackgroundColor;

  /// Background color for group subtotal rows.
  final PdfColor subtotalBackgroundColor;

  /// Alternate row background color when [stripedRows] is enabled.
  final PdfColor stripedRowColor;

  /// Optional right column text in the page header.
  final String? headerRightText;

  /// Optional center column text in the page header.
  final String? headerCenterText;

  /// Optional base64-encoded company logo rendered in the center header column.
  final String? headerCenterLogoBase64;

  /// Optional left column text in the page header.
  final String? headerLeftText;

  /// Optional custom text in the page footer.
  final String? footerText;

  /// Whether to repeat the full page header on pages after page 1.
  final bool repeatHeaderOnAllPages;

  /// Whether to repeat the table column header row at the top of each page.
  final bool repeatTableHeaderOnAllPages;

  /// Preferred font family identifier for PDF rendering.
  final String fontFamily;

  /// Returns a copy with overridden fields.
  PdfReportOptions copyWith({
    PdfPageSize? pageSize,
    PdfOrientation? orientation,
    ReportLayoutStyle? layoutStyle,
    double? margin,
    bool? includePageNumbers,
    bool? includeTimestamp,
    pw.Font? baseFont,
    pw.Font? boldFont,
    Uint8List? baseFontBytes,
    Uint8List? boldFontBytes,
    double? titleFontSize,
    double? subtitleFontSize,
    double? headerFontSize,
    double? bodyFontSize,
    double? footerFontSize,
    double? cellPadding,
    bool? showGridLines,
    bool? stripedRows,
    int? maxPages,
    int? tableChunkSize,
    PdfColor? primaryColor,
    PdfColor? headerBackgroundColor,
    PdfColor? subtotalBackgroundColor,
    PdfColor? stripedRowColor,
    String? headerRightText,
    String? headerCenterText,
    String? headerCenterLogoBase64,
    String? headerLeftText,
    String? footerText,
    bool? repeatHeaderOnAllPages,
    bool? repeatTableHeaderOnAllPages,
    String? fontFamily,
  }) => PdfReportOptions(
    pageSize: pageSize ?? this.pageSize,
    orientation: orientation ?? this.orientation,
    layoutStyle: layoutStyle ?? this.layoutStyle,
    margin: margin ?? this.margin,
    includePageNumbers: includePageNumbers ?? this.includePageNumbers,
    includeTimestamp: includeTimestamp ?? this.includeTimestamp,
    baseFont: baseFont ?? this.baseFont,
    boldFont: boldFont ?? this.boldFont,
    baseFontBytes: baseFontBytes ?? this.baseFontBytes,
    boldFontBytes: boldFontBytes ?? this.boldFontBytes,
    titleFontSize: titleFontSize ?? this.titleFontSize,
    subtitleFontSize: subtitleFontSize ?? this.subtitleFontSize,
    headerFontSize: headerFontSize ?? this.headerFontSize,
    bodyFontSize: bodyFontSize ?? this.bodyFontSize,
    footerFontSize: footerFontSize ?? this.footerFontSize,
    cellPadding: cellPadding ?? this.cellPadding,
    showGridLines: showGridLines ?? this.showGridLines,
    stripedRows: stripedRows ?? this.stripedRows,
    maxPages: maxPages ?? this.maxPages,
    tableChunkSize: tableChunkSize ?? this.tableChunkSize,
    primaryColor: primaryColor ?? this.primaryColor,
    headerBackgroundColor: headerBackgroundColor ?? this.headerBackgroundColor,
    subtotalBackgroundColor:
        subtotalBackgroundColor ?? this.subtotalBackgroundColor,
    stripedRowColor: stripedRowColor ?? this.stripedRowColor,
    headerRightText: headerRightText ?? this.headerRightText,
    headerCenterText: headerCenterText ?? this.headerCenterText,
    headerCenterLogoBase64:
        headerCenterLogoBase64 ?? this.headerCenterLogoBase64,
    headerLeftText: headerLeftText ?? this.headerLeftText,
    footerText: footerText ?? this.footerText,
    repeatHeaderOnAllPages:
        repeatHeaderOnAllPages ?? this.repeatHeaderOnAllPages,
    repeatTableHeaderOnAllPages:
        repeatTableHeaderOnAllPages ?? this.repeatTableHeaderOnAllPages,
    fontFamily: fontFamily ?? this.fontFamily,
  );

  /// Applies user [PdfPrintSettings] onto this [PdfReportOptions].
  PdfReportOptions applyPrintSettings(PdfPrintSettings settings) => copyWith(
    headerRightText: settings.headerRightText,
    headerCenterText: settings.headerCenterText,
    headerLeftText: settings.headerLeftText,
    footerText: settings.footerText,
    repeatTableHeaderOnAllPages: settings.repeatTableHeaderOnAllPages,
    fontFamily: settings.fontFamily,
  );

  /// Resolves the concrete [PdfPageFormat] combining size, orientation, and margins.
  PdfPageFormat resolvePageFormat() {
    var format = switch (pageSize) {
      PdfPageSize.a4 => PdfPageFormat.a4,
      PdfPageSize.a5 => PdfPageFormat.a5,
      PdfPageSize.letter => PdfPageFormat.letter,
    };

    if (orientation == PdfOrientation.landscape) {
      format = format.landscape;
    }

    return format.copyWith(
      marginTop: margin,
      marginBottom: margin,
      marginLeft: margin,
      marginRight: margin,
    );
  }
}
