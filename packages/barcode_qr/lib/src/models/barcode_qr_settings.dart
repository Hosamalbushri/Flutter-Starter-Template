import 'package:flutter/foundation.dart';

import 'barcode_qr_models.dart';

/// Pure-Dart configuration model for `barcode_qr` scanning and rapid-scan UX.
///
/// Decoupled from `core_settings`; host apps can optionally populate this via
/// `BarcodeScannerHelper.settingsResolver`.
@immutable
class BarcodeQrSettings {
  const BarcodeQrSettings({
    this.rapidScanCooldownMs = 600,
    this.enableHaptics = true,
    this.enableSoundBeep = true,
    this.autoStartTorch = false,
    this.useScanWindow = true,
    this.allowGalleryPick = true,
    this.allowCameraSwitch = true,
    this.enableZoom = true,
    this.prefer1DWarehouseFormats = false,
    this.enableHardwareScanner = true,
  });

  factory BarcodeQrSettings.fromJson(Map<String, Object?> json) {
    return BarcodeQrSettings(
      rapidScanCooldownMs: _parseInt(
        json['rapidScanCooldownMs'],
        600,
      ).clamp(150, 5000),
      enableHaptics: _parseBool(json['enableHaptics'], true),
      enableSoundBeep: _parseBool(json['enableSoundBeep'], true),
      autoStartTorch: _parseBool(json['autoStartTorch'], false),
      useScanWindow: _parseBool(json['useScanWindow'], true),
      allowGalleryPick: _parseBool(json['allowGalleryPick'], true),
      allowCameraSwitch: _parseBool(json['allowCameraSwitch'], true),
      enableZoom: _parseBool(json['enableZoom'], true),
      prefer1DWarehouseFormats: _parseBool(
        json['prefer1DWarehouseFormats'],
        false,
      ),
      enableHardwareScanner: _parseBool(json['enableHardwareScanner'], true),
    );
  }

  /// Minimum interval (in milliseconds) before the same barcode is emitted
  /// again during rapid continuous scanning.
  final int rapidScanCooldownMs;

  /// Whether to trigger haptic feedback when a barcode is detected.
  final bool enableHaptics;

  /// Whether to play a short system beep/click sound on detection.
  final bool enableSoundBeep;

  /// Whether to turn on the camera flashlight automatically when opening.
  final bool autoStartTorch;

  /// Whether to restrict scanning to the centered overlay window.
  final bool useScanWindow;

  /// Whether to show the gallery image picker button.
  final bool allowGalleryPick;

  /// Whether to show the front/rear camera switch button.
  final bool allowCameraSwitch;

  /// Whether pinch-to-zoom and the zoom slider are enabled.
  final bool enableZoom;

  /// Restricts camera detection to 1D warehouse/retail formats for faster
  /// frame decoding when 2D QR codes are not needed.
  final bool prefer1DWarehouseFormats;

  /// Enables global HID keyboard-wedge hardware barcode scanner listener.
  final bool enableHardwareScanner;

  static const List<BarcodeCodeFormat> warehouse1DFormats = [
    BarcodeCodeFormat.code128,
    BarcodeCodeFormat.ean13,
    BarcodeCodeFormat.ean8,
    BarcodeCodeFormat.upcA,
    BarcodeCodeFormat.upcE,
    BarcodeCodeFormat.itf,
    BarcodeCodeFormat.code39,
    BarcodeCodeFormat.code93,
  ];

  Map<String, Object?> toJson() => <String, Object?>{
    'rapidScanCooldownMs': rapidScanCooldownMs,
    'enableHaptics': enableHaptics,
    'enableSoundBeep': enableSoundBeep,
    'autoStartTorch': autoStartTorch,
    'useScanWindow': useScanWindow,
    'allowGalleryPick': allowGalleryPick,
    'allowCameraSwitch': allowCameraSwitch,
    'enableZoom': enableZoom,
    'prefer1DWarehouseFormats': prefer1DWarehouseFormats,
    'enableHardwareScanner': enableHardwareScanner,
  };

  /// Converts these settings into a [BarcodeScanConfig].
  BarcodeScanConfig toScanConfig({
    bool autoCloseOnDetect = true,
    Duration? cooldownOverride,
    List<BarcodeCodeFormat> allowedFormats = const [],
    String? title,
    String? hintText,
  }) {
    final effectiveFormats = allowedFormats.isNotEmpty
        ? allowedFormats
        : (prefer1DWarehouseFormats
              ? warehouse1DFormats
              : const <BarcodeCodeFormat>[]);
    return BarcodeScanConfig(
      allowedFormats: effectiveFormats,
      allowGalleryPick: allowGalleryPick,
      allowTorch: true,
      allowCameraSwitch: allowCameraSwitch,
      autoCloseOnDetect: autoCloseOnDetect,
      enableHaptics: enableHaptics,
      enableSoundBeep: enableSoundBeep,
      autoStartTorch: autoStartTorch,
      enableZoom: enableZoom,
      useScanWindow: useScanWindow,
      cooldown: cooldownOverride ?? Duration(milliseconds: rapidScanCooldownMs),
      title: title,
      hintText: hintText,
    );
  }

  BarcodeQrSettings copyWith({
    int? rapidScanCooldownMs,
    bool? enableHaptics,
    bool? enableSoundBeep,
    bool? autoStartTorch,
    bool? useScanWindow,
    bool? allowGalleryPick,
    bool? allowCameraSwitch,
    bool? enableZoom,
    bool? prefer1DWarehouseFormats,
    bool? enableHardwareScanner,
  }) {
    return BarcodeQrSettings(
      rapidScanCooldownMs: rapidScanCooldownMs ?? this.rapidScanCooldownMs,
      enableHaptics: enableHaptics ?? this.enableHaptics,
      enableSoundBeep: enableSoundBeep ?? this.enableSoundBeep,
      autoStartTorch: autoStartTorch ?? this.autoStartTorch,
      useScanWindow: useScanWindow ?? this.useScanWindow,
      allowGalleryPick: allowGalleryPick ?? this.allowGalleryPick,
      allowCameraSwitch: allowCameraSwitch ?? this.allowCameraSwitch,
      enableZoom: enableZoom ?? this.enableZoom,
      prefer1DWarehouseFormats:
          prefer1DWarehouseFormats ?? this.prefer1DWarehouseFormats,
      enableHardwareScanner:
          enableHardwareScanner ?? this.enableHardwareScanner,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BarcodeQrSettings &&
          rapidScanCooldownMs == other.rapidScanCooldownMs &&
          enableHaptics == other.enableHaptics &&
          enableSoundBeep == other.enableSoundBeep &&
          autoStartTorch == other.autoStartTorch &&
          useScanWindow == other.useScanWindow &&
          allowGalleryPick == other.allowGalleryPick &&
          allowCameraSwitch == other.allowCameraSwitch &&
          enableZoom == other.enableZoom &&
          prefer1DWarehouseFormats == other.prefer1DWarehouseFormats &&
          enableHardwareScanner == other.enableHardwareScanner;

  @override
  int get hashCode => Object.hash(
    rapidScanCooldownMs,
    enableHaptics,
    enableSoundBeep,
    autoStartTorch,
    useScanWindow,
    allowGalleryPick,
    allowCameraSwitch,
    enableZoom,
    prefer1DWarehouseFormats,
    enableHardwareScanner,
  );

  static bool _parseBool(Object? value, bool fallback) {
    if (value is bool) return value;
    if (value is String) {
      if (value.toLowerCase() == 'true') return true;
      if (value.toLowerCase() == 'false') return false;
    }
    return fallback;
  }

  static int _parseInt(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }
}
