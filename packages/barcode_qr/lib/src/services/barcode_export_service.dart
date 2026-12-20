import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../models/barcode_qr_models.dart';
import 'barcode_file_saver_stub.dart'
    if (dart.library.io) 'barcode_file_saver_io.dart'
    as file_saver;

/// Descriptor for a single label in a printable barcode label sheet.
@immutable
class BarcodeLabelItem {
  const BarcodeLabelItem({
    required this.data,
    this.format = BarcodeCodeFormat.code128,
    this.title,
  });

  final String data;
  final BarcodeCodeFormat format;
  final String? title;
}

/// Utilities for exporting and sharing generated barcodes/QR codes as SVG or
/// PNG images.
abstract final class BarcodeExportService {
  /// Generates an SVG string for [data] in the given [format].
  static String toSvg(
    String data, {
    BarcodeCodeFormat format = BarcodeCodeFormat.qrCode,
    double width = 240,
    double height = 240,
    bool drawText = true,
  }) {
    final barcode = format.toBarcode();
    return barcode.toSvg(
      data,
      width: width,
      height: height,
      drawText: drawText,
    );
  }

  /// Captures a widget wrapped in a [RepaintBoundary] with [boundaryKey] as
  /// PNG bytes.
  static Future<Uint8List?> capturePng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  /// Shares [svgContent] as an `.svg` file via the OS share sheet.
  static Future<void> shareSvg(
    String svgContent, {
    String fileName = 'barcode.svg',
    String? subject,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(svgContent));
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'image/svg+xml', name: fileName),
        ],
        subject: subject,
      ),
    );
  }

  /// Shares [pngBytes] as a `.png` image via the OS share sheet.
  static Future<void> sharePng(
    Uint8List pngBytes, {
    String fileName = 'barcode.png',
    String? subject,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(pngBytes, mimeType: 'image/png', name: fileName),
        ],
        subject: subject,
      ),
    );
  }

  /// Writes [bytes] to `<directoryPath>/<fileName>` and returns the saved path.
  static Future<String> saveToFile(
    Uint8List bytes, {
    required String directoryPath,
    required String fileName,
  }) {
    final safeName = fileName.replaceAll(RegExp('[^a-zA-Z0-9._-]'), '_');
    return file_saver.saveBytesToFile(
      bytes,
      directoryPath: directoryPath,
      fileName: safeName,
    );
  }

  /// Builds a printable multi-column SVG label sheet for [items].
  static String buildLabelSheetSvg(
    List<BarcodeLabelItem> items, {
    int columns = 3,
    double labelWidth = 180,
    double labelHeight = 90,
    double gap = 16,
  }) {
    if (items.isEmpty) {
      return '<svg xmlns="http://www.w3.org/2000/svg" width="0" height="0"/>';
    }
    final safeCols = columns < 1 ? 1 : columns;
    final rows = (items.length / safeCols).ceil();
    final totalWidth = safeCols * labelWidth + (safeCols + 1) * gap;
    final totalHeight = rows * labelHeight + (rows + 1) * gap;

    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'width="$totalWidth" height="$totalHeight" '
        'viewBox="0 0 $totalWidth $totalHeight">',
      );

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (!item.format.isValidData(item.data)) continue;
      final col = i % safeCols;
      final row = i ~/ safeCols;
      final x = gap + col * (labelWidth + gap);
      final y = gap + row * (labelHeight + gap);
      final innerSvg = toSvg(
        item.data,
        format: item.format,
        width: labelWidth - 16,
        height: item.format.is2D ? labelHeight - 24 : labelHeight - 28,
        drawText: !item.format.is2D,
      );
      final strippedInner = innerSvg
          .replaceFirst(RegExp(r'^<\?xml[^>]*\?>\s*'), '')
          .replaceFirst(RegExp('<svg[^>]*>'), '')
          .replaceFirst(RegExp(r'</svg>\s*$'), '');
      buf.writeln('<g transform="translate($x,$y)">');
      if (item.title != null && item.title!.isNotEmpty) {
        final escaped = const HtmlEscape().convert(item.title!);
        buf.writeln(
          '<text x="${labelWidth / 2}" y="12" text-anchor="middle" '
          'font-size="10" font-family="sans-serif">$escaped</text>',
        );
      }
      buf.writeln('<g transform="translate(8,18)">$strippedInner</g>');
      buf.writeln('</g>');
    }
    buf.writeln('</svg>');
    return buf.toString();
  }
}
