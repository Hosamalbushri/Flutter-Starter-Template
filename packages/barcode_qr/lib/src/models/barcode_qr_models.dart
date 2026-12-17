import 'package:barcode/barcode.dart' as bc;
import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart' as ms;

/// Supported 1D and 2D barcode / QR formats across scanning and generation.
enum BarcodeCodeFormat {
  qrCode('QR Code', is2D: true),
  aztec('Aztec', is2D: true),
  dataMatrix('Data Matrix', is2D: true),
  pdf417('PDF417', is2D: true),
  code128('Code 128', is2D: false),
  code39('Code 39', is2D: false),
  code93('Code 93', is2D: false),
  ean13('EAN-13', is2D: false),
  ean8('EAN-8', is2D: false),
  upcA('UPC-A', is2D: false),
  upcE('UPC-E', is2D: false),
  itf('ITF', is2D: false),
  codabar('Codabar', is2D: false);

  const BarcodeCodeFormat(this.label, {required this.is2D});

  /// Human-readable display label.
  final String label;

  /// Whether this format is a 2D matrix code (square aspect ratio).
  final bool is2D;

  /// Maps to `package:barcode`'s [bc.Barcode] generator.
  bc.Barcode toBarcode({
    bc.BarcodeQRCorrectionLevel qrErrorLevel =
        bc.BarcodeQRCorrectionLevel.medium,
  }) => switch (this) {
    BarcodeCodeFormat.qrCode => bc.Barcode.qrCode(
      errorCorrectLevel: qrErrorLevel,
    ),
    BarcodeCodeFormat.aztec => bc.Barcode.aztec(),
    BarcodeCodeFormat.dataMatrix => bc.Barcode.dataMatrix(),
    BarcodeCodeFormat.pdf417 => bc.Barcode.pdf417(),
    BarcodeCodeFormat.code128 => bc.Barcode.code128(),
    BarcodeCodeFormat.code39 => bc.Barcode.code39(),
    BarcodeCodeFormat.code93 => bc.Barcode.code93(),
    BarcodeCodeFormat.ean13 => bc.Barcode.ean13(),
    BarcodeCodeFormat.ean8 => bc.Barcode.ean8(),
    BarcodeCodeFormat.upcA => bc.Barcode.upcA(),
    BarcodeCodeFormat.upcE => bc.Barcode.upcE(),
    BarcodeCodeFormat.itf => bc.Barcode.itf(),
    BarcodeCodeFormat.codabar => bc.Barcode.codabar(),
  };

  /// Maps to `mobile_scanner`'s [ms.BarcodeFormat] for scanner filtering.
  ms.BarcodeFormat toMobileScannerFormat() => switch (this) {
    BarcodeCodeFormat.qrCode => ms.BarcodeFormat.qrCode,
    BarcodeCodeFormat.aztec => ms.BarcodeFormat.aztec,
    BarcodeCodeFormat.dataMatrix => ms.BarcodeFormat.dataMatrix,
    BarcodeCodeFormat.pdf417 => ms.BarcodeFormat.pdf417,
    BarcodeCodeFormat.code128 => ms.BarcodeFormat.code128,
    BarcodeCodeFormat.code39 => ms.BarcodeFormat.code39,
    BarcodeCodeFormat.code93 => ms.BarcodeFormat.code93,
    BarcodeCodeFormat.ean13 => ms.BarcodeFormat.ean13,
    BarcodeCodeFormat.ean8 => ms.BarcodeFormat.ean8,
    BarcodeCodeFormat.upcA => ms.BarcodeFormat.upcA,
    BarcodeCodeFormat.upcE => ms.BarcodeFormat.upcE,
    BarcodeCodeFormat.itf => ms.BarcodeFormat.itf14,
    BarcodeCodeFormat.codabar => ms.BarcodeFormat.codabar,
  };

  /// Converts a `mobile_scanner` [ms.BarcodeFormat] to [BarcodeCodeFormat].
  static BarcodeCodeFormat? fromMobileScanner(ms.BarcodeFormat format) =>
      switch (format) {
        ms.BarcodeFormat.qrCode => BarcodeCodeFormat.qrCode,
        ms.BarcodeFormat.aztec => BarcodeCodeFormat.aztec,
        ms.BarcodeFormat.dataMatrix => BarcodeCodeFormat.dataMatrix,
        ms.BarcodeFormat.pdf417 => BarcodeCodeFormat.pdf417,
        ms.BarcodeFormat.code128 => BarcodeCodeFormat.code128,
        ms.BarcodeFormat.code39 => BarcodeCodeFormat.code39,
        ms.BarcodeFormat.code93 => BarcodeCodeFormat.code93,
        ms.BarcodeFormat.ean13 => BarcodeCodeFormat.ean13,
        ms.BarcodeFormat.ean8 => BarcodeCodeFormat.ean8,
        ms.BarcodeFormat.upcA => BarcodeCodeFormat.upcA,
        ms.BarcodeFormat.upcE => BarcodeCodeFormat.upcE,
        ms.BarcodeFormat.itf14 => BarcodeCodeFormat.itf,
        ms.BarcodeFormat.codabar => BarcodeCodeFormat.codabar,
        _ => null,
      };

  /// Validates whether [data] can be encoded in this format.
  bool isValidData(String data) {
    if (data.isEmpty) return false;
    return toBarcode().isValid(data);
  }
}

/// Typed representation of a scanned barcode/QR code.
@immutable
class BarcodeScanResult {
  const BarcodeScanResult({
    required this.rawValue,
    required this.scannedAt,
    this.format,
    this.displayValue,
  });

  /// Raw decoded string from the barcode/QR code.
  final String rawValue;

  /// Detected format, or `null` if the platform reported an unknown format.
  final BarcodeCodeFormat? format;

  /// Human-friendly display string if provided by the scanner.
  final String? displayValue;

  /// Timestamp when the code was detected.
  final DateTime scannedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BarcodeScanResult &&
          rawValue == other.rawValue &&
          format == other.format &&
          displayValue == other.displayValue &&
          scannedAt == other.scannedAt;

  @override
  int get hashCode => Object.hash(rawValue, format, displayValue, scannedAt);
}

/// Configuration for `AppBarcodeScannerView` and `AppBarcodeScannerScreen`.
@immutable
class BarcodeScanConfig {
  const BarcodeScanConfig({
    this.allowedFormats = const [],
    this.allowGalleryPick = true,
    this.allowTorch = true,
    this.allowCameraSwitch = true,
    this.autoCloseOnDetect = true,
    this.enableHaptics = true,
    this.enableSoundBeep = false,
    this.autoStartTorch = false,
    this.enableZoom = true,
    this.useScanWindow = true,
    this.cooldown = const Duration(seconds: 2),
    this.title,
    this.hintText,
  });

  /// Restricts detection to specific formats. Empty means all formats.
  final List<BarcodeCodeFormat> allowedFormats;

  /// Whether to show a button to scan an image from the photo gallery.
  final bool allowGalleryPick;

  /// Whether to show the flashlight/torch toggle button.
  final bool allowTorch;

  /// Whether to show the front/rear camera switch button.
  final bool allowCameraSwitch;

  /// Whether `AppBarcodeScannerScreen` automatically pops with the first
  /// detected [BarcodeScanResult].
  final bool autoCloseOnDetect;

  /// Whether to trigger haptic feedback when a code is detected.
  final bool enableHaptics;

  /// Whether to play a short system click/beep sound when a code is detected.
  final bool enableSoundBeep;

  /// Whether to turn on the flashlight/torch automatically when the camera starts.
  final bool autoStartTorch;

  /// Whether pinch-to-zoom and the zoom slider are enabled.
  final bool enableZoom;

  /// Whether to restrict scanning to the centered overlay window.
  final bool useScanWindow;

  /// Minimum interval before the same `rawValue` is emitted again.
  final Duration cooldown;

  /// Optional app bar title override.
  final String? title;

  /// Optional instruction text shown below the scan frame.
  final String? hintText;
}

/// An item accumulated during a batch scanning session.
@immutable
class BarcodeBatchItem {
  const BarcodeBatchItem({
    required this.rawValue,
    required this.scannedAt,
    this.format,
    this.quantity = 1,
  });

  final String rawValue;
  final BarcodeCodeFormat? format;
  final int quantity;
  final DateTime scannedAt;

  BarcodeBatchItem copyWith({int? quantity, DateTime? scannedAt}) =>
      BarcodeBatchItem(
        rawValue: rawValue,
        format: format,
        quantity: quantity ?? this.quantity,
        scannedAt: scannedAt ?? this.scannedAt,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BarcodeBatchItem &&
          rawValue == other.rawValue &&
          format == other.format &&
          quantity == other.quantity &&
          scannedAt == other.scannedAt;

  @override
  int get hashCode => Object.hash(rawValue, format, quantity, scannedAt);
}

/// Outcome status reported back to `AppBarcodeRapidScannerScreen` after
/// processing a single rapid scan.
enum BarcodeRapidScanStatus { matched, notFound, error, ignored }

/// Live feedback banner model returned by rapid-scan handlers so the scanner
/// can display instant visual status without closing the camera.
@immutable
class BarcodeRapidScanFeedback {
  const BarcodeRapidScanFeedback({
    required this.status,
    required this.title,
    this.subtitle,
    this.badgeText,
  });

  final BarcodeRapidScanStatus status;
  final String title;
  final String? subtitle;
  final String? badgeText;
}
