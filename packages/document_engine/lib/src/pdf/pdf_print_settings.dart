import 'package:meta/meta.dart';

/// User-configurable PDF print header, footer, and font settings.
@immutable
class PdfPrintSettings {
  /// Creates a [PdfPrintSettings] instance.
  const PdfPrintSettings({
    this.headerRightText,
    this.headerCenterText,
    this.headerLeftText,
    this.footerText,
    this.repeatTableHeaderOnAllPages = true,
    this.fontFamily = 'tradi',
  });

  /// Deserializes [PdfPrintSettings] from a JSON map.
  factory PdfPrintSettings.fromJson(Map<String, Object?> json) {
    return PdfPrintSettings(
      headerRightText: json['headerRightText'] as String?,
      headerCenterText: json['headerCenterText'] as String?,
      headerLeftText: json['headerLeftText'] as String?,
      footerText: json['footerText'] as String?,
      repeatTableHeaderOnAllPages:
          json['repeatTableHeaderOnAllPages'] as bool? ?? true,
      fontFamily: json['fontFamily'] as String? ?? 'tradi',
    );
  }

  /// Text rendered in the right header column.
  final String? headerRightText;

  /// Text rendered in the center header column.
  final String? headerCenterText;

  /// Text rendered in the left header column.
  final String? headerLeftText;

  /// Custom text rendered in the page footer.
  final String? footerText;

  /// Whether to repeat the table column header row on every PDF page.
  final bool repeatTableHeaderOnAllPages;

  /// Preferred font family name for printed PDF documents.
  final String fontFamily;

  /// Whether at least one header column has non-empty text.
  bool get hasHeaderColumns =>
      (headerRightText?.trim().isNotEmpty ?? false) ||
      (headerCenterText?.trim().isNotEmpty ?? false) ||
      (headerLeftText?.trim().isNotEmpty ?? false);

  /// Returns a copy with the specified fields replaced.
  PdfPrintSettings copyWith({
    String? headerRightText,
    String? headerCenterText,
    String? headerLeftText,
    String? footerText,
    bool? repeatTableHeaderOnAllPages,
    String? fontFamily,
  }) {
    return PdfPrintSettings(
      headerRightText: headerRightText ?? this.headerRightText,
      headerCenterText: headerCenterText ?? this.headerCenterText,
      headerLeftText: headerLeftText ?? this.headerLeftText,
      footerText: footerText ?? this.footerText,
      repeatTableHeaderOnAllPages:
          repeatTableHeaderOnAllPages ?? this.repeatTableHeaderOnAllPages,
      fontFamily: fontFamily ?? this.fontFamily,
    );
  }

  /// Serializes this [PdfPrintSettings] to a JSON map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'headerRightText': headerRightText,
      'headerCenterText': headerCenterText,
      'headerLeftText': headerLeftText,
      'footerText': footerText,
      'repeatTableHeaderOnAllPages': repeatTableHeaderOnAllPages,
      'fontFamily': fontFamily,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PdfPrintSettings &&
            runtimeType == other.runtimeType &&
            headerRightText == other.headerRightText &&
            headerCenterText == other.headerCenterText &&
            headerLeftText == other.headerLeftText &&
            footerText == other.footerText &&
            repeatTableHeaderOnAllPages == other.repeatTableHeaderOnAllPages &&
            fontFamily == other.fontFamily;
  }

  @override
  int get hashCode => Object.hash(
    headerRightText,
    headerCenterText,
    headerLeftText,
    footerText,
    repeatTableHeaderOnAllPages,
    fontFamily,
  );
}
