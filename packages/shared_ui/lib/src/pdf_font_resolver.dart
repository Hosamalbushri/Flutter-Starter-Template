import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';

/// Resolves user-selected font families (including any Google Font) into
/// isolate-sendable TTF bytes with an in-memory + disk cache for optimal
/// PDF printing performance.
abstract final class PdfFontResolver {
  static const Set<String> _builtInFonts = <String>{
    '',
    'tradi',
    'traditional_arabic',
    'traditional arabic',
    'traditional-arabic',
    'cairo',
    'dejavu_sans',
    'helvetica',
    'courier',
    'times',
  };

  static final Map<String, (Uint8List regular, Uint8List? bold)> _memoryCache =
      <String, (Uint8List, Uint8List?)>{};

  static Map<String, String>? _googleFamilyIndex;

  /// Clears the in-memory font byte cache (primarily for testing).
  @visibleForTesting
  static void clearCache() {
    _memoryCache.clear();
  }

  /// Resolves `options.fontFamily` into [PdfReportOptions.baseFontBytes] and
  /// [PdfReportOptions.boldFontBytes] when a custom/Google Font is selected.
  ///
  /// Built-in PDF fonts (`dejavu_sans`, `helvetica`, `courier`, `times`) are
  /// returned untouched with zero overhead. If a Google Font cannot be loaded
  /// (e.g. offline before first cache), returns [options] untouched so PDF
  /// rendering falls back cleanly to the bundled DejaVu Sans Unicode font.
  static Future<PdfReportOptions> resolve(PdfReportOptions options) async {
    if (options.baseFont != null || options.baseFontBytes != null) {
      return options;
    }

    final normalized = options.fontFamily.trim().toLowerCase();
    if (_builtInFonts.contains(normalized)) {
      return options;
    }

    final cached = _memoryCache[normalized];
    if (cached != null) {
      return options.copyWith(
        baseFontBytes: cached.$1,
        boldFontBytes: cached.$2,
      );
    }

    if (kIsWeb) {
      return options;
    }

    final canonicalFamily = _resolveGoogleFamilyName(options.fontFamily);
    if (canonicalFamily == null) {
      return options;
    }

    try {
      final supportDir = await getApplicationSupportDirectory();
      var pair = await _readCachedTtfPair(supportDir, canonicalFamily);

      if (pair == null) {
        // Trigger google_fonts download & disk caching for regular + bold.
        GoogleFonts.getFont(canonicalFamily, fontWeight: FontWeight.w400);
        GoogleFonts.getFont(canonicalFamily, fontWeight: FontWeight.w700);
        await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 8));
        pair = await _readCachedTtfPair(supportDir, canonicalFamily);
      }

      if (pair == null) {
        return options;
      }

      _memoryCache[normalized] = pair;
      return options.copyWith(
        baseFontBytes: pair.$1,
        boldFontBytes: pair.$2,
      );
    } on Object {
      // Offline, unsupported platform, or test environment: fall back to
      // BundledPdfFonts (DejaVu Sans) without failing print/preview.
      return options;
    }
  }

  static String? _resolveGoogleFamilyName(String rawFamily) {
    final trimmed = rawFamily.trim();
    if (trimmed.isEmpty) return null;
    final index = _googleFamilyIndex ??= <String, String>{
      for (final key in GoogleFonts.asMap().keys) key.toLowerCase(): key,
    };
    return index[trimmed.toLowerCase()];
  }

  static Future<(Uint8List, Uint8List?)?> _readCachedTtfPair(
    Directory dir,
    String family,
  ) async {
    if (!dir.existsSync()) return null;
    final prefix = '${family}_';
    File? regularFile;
    File? boldFile;
    File? anyFile;

    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith(prefix) || !name.endsWith('.ttf')) continue;
      anyFile ??= entity;
      if (name.contains('_regular_')) {
        regularFile = entity;
      } else if (name.contains('_700_') || name.contains('_bold_')) {
        boldFile = entity;
      }
    }

    final targetRegular = regularFile ?? anyFile;
    if (targetRegular == null) return null;
    final regularBytes = await targetRegular.readAsBytes();
    if (regularBytes.isEmpty) return null;

    Uint8List? boldBytes;
    if (boldFile != null && boldFile.path != targetRegular.path) {
      final readBold = await boldFile.readAsBytes();
      if (readBold.isNotEmpty) {
        boldBytes = readBold;
      }
    }
    return (regularBytes, boldBytes);
  }
}
