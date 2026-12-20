import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import 'bundled_cairo.dart';
import 'bundled_dejavu_sans.dart';
import 'bundled_traditional_arabic.dart';

/// Offline Unicode fonts used when callers do not provide their own PDF fonts.
///
/// Traditional Arabic (`tradi`), Cairo (`cairo`), and DejaVu Sans (`dejavu_sans`)
/// are bundled offline with full Arabic shaping support. Built-in PDF Type1
/// families (`helvetica`, `courier`, `times`) and custom registered TTF
/// families are also resolved by [resolve].
abstract final class BundledPdfFonts {
  static final RegExp _whitespace = RegExp(r'\s');
  static pw.Font? _dejaVuRegular;
  static pw.Font? _dejaVuBold;
  static pw.Font? _tradiRegular;
  static pw.Font? _tradiBold;
  static pw.Font? _cairoRegular;
  static pw.Font? _cairoBold;
  static final Map<String, (pw.Font, pw.Font)> _customFamilies =
      <String, (pw.Font, pw.Font)>{};

  static pw.Font get regular => traditionalArabicRegular;

  static pw.Font get bold => traditionalArabicBold;

  static pw.Font get traditionalArabicRegular => _tradiRegular ??= pw.Font.ttf(
    _decodeFont(bundledTraditionalArabicRegularBase64),
  );

  static pw.Font get traditionalArabicBold => _tradiBold ??= pw.Font.ttf(
    _decodeFont(bundledTraditionalArabicBoldBase64),
  );

  static pw.Font get cairoRegular => _cairoRegular ??= pw.Font.ttf(
    _decodeFont(bundledCairoRegularBase64),
  );

  static pw.Font get cairoBold => _cairoBold ??= pw.Font.ttf(
    _decodeFont(bundledCairoBoldBase64),
  );

  static pw.Font get dejaVuSansRegular => _dejaVuRegular ??= pw.Font.ttf(
    _decodeFont(bundledDejaVuSansRegularBase64),
  );

  static pw.Font get dejaVuSansBold => _dejaVuBold ??= pw.Font.ttf(
    _decodeFont(bundledDejaVuSansBoldBase64),
  );

  /// Registers a custom [regular] (and optional [bold]) font pair under
  /// [familyName] so it can be selected via `PdfReportOptions.fontFamily`.
  static void registerFontFamily(
    String familyName,
    pw.Font regular, [
    pw.Font? bold,
  ]) {
    _customFamilies[familyName.trim().toLowerCase()] = (
      regular,
      bold ?? regular,
    );
  }

  /// Resolves a `(regular, bold)` [pw.Font] pair for [fontFamily].
  static (pw.Font, pw.Font) resolve(String fontFamily) {
    final normalized = fontFamily.trim().toLowerCase();
    final custom = _customFamilies[normalized];
    if (custom != null) return custom;
    return switch (normalized) {
      'tradi' ||
      'traditional_arabic' ||
      'traditional arabic' ||
      'traditional-arabic' => (traditionalArabicRegular, traditionalArabicBold),
      'cairo' => (cairoRegular, cairoBold),
      'dejavu_sans' || 'dejavu sans' => (dejaVuSansRegular, dejaVuSansBold),
      'helvetica' => (pw.Font.helvetica(), pw.Font.helveticaBold()),
      'courier' => (pw.Font.courier(), pw.Font.courierBold()),
      'times' => (pw.Font.times(), pw.Font.timesBold()),
      _ => (traditionalArabicRegular, traditionalArabicBold),
    };
  }

  static ByteData _decodeFont(String encoded) {
    final bytes = base64Decode(encoded.replaceAll(_whitespace, ''));
    return ByteData.sublistView(bytes);
  }
}
