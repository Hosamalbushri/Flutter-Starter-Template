import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'stock_quantity_breakdown.dart';

/// Behavior when a scanned barcode does not match any item in the session.
enum StockUnknownBarcodeBehavior {
  /// Show the action sheet asking whether to add, link, or dismiss.
  ask,

  /// Do not open any modal; show a non-blocking warning toast/banner only.
  ignoreToast,

  /// Silently ignore unknown barcodes with no modal or warning toast.
  ignoreSilent,

  /// Open the add-item sheet immediately with the scanned barcode prefilled.
  openAdd;

  static StockUnknownBarcodeBehavior fromName(Object? raw) {
    final value = raw?.toString().trim();
    return switch (value) {
      'ignore_toast' ||
      'ignoreToast' => StockUnknownBarcodeBehavior.ignoreToast,
      'ignore_silent' ||
      'ignoreSilent' => StockUnknownBarcodeBehavior.ignoreSilent,
      'open_add' || 'openAdd' => StockUnknownBarcodeBehavior.openAdd,
      _ => StockUnknownBarcodeBehavior.ask,
    };
  }

  String toStorageValue() => switch (this) {
    StockUnknownBarcodeBehavior.ask => 'ask',
    StockUnknownBarcodeBehavior.ignoreToast => 'ignore_toast',
    StockUnknownBarcodeBehavior.ignoreSilent => 'ignore_silent',
    StockUnknownBarcodeBehavior.openAdd => 'open_add',
  };
}

/// Behavior when a scanned barcode matches an existing item in stock count.
enum StockMatchedBarcodeBehavior {
  /// Automatically add +1 (in the active/default unit) to counted quantity.
  incrementByOne,

  /// Open the item's details / quantity edit sheet without auto-incrementing.
  openDetails;

  static StockMatchedBarcodeBehavior fromName(Object? raw) {
    final value = raw?.toString().trim();
    return switch (value) {
      'open_details' ||
      'openDetails' => StockMatchedBarcodeBehavior.openDetails,
      _ => StockMatchedBarcodeBehavior.incrementByOne,
    };
  }

  String toStorageValue() => switch (this) {
    StockMatchedBarcodeBehavior.incrementByOne => 'increment',
    StockMatchedBarcodeBehavior.openDetails => 'open_details',
  };
}

/// Feature-level settings for `feature_stock_count`.
///
/// Decoupled from `core_settings`; host apps can optionally wire
/// [settingsResolver] to read persisted/synced values.
@immutable
class StockCountSettings {
  const StockCountSettings({
    this.matchedBarcodeBehavior = StockMatchedBarcodeBehavior.incrementByOne,
    this.unknownBarcodeBehavior = StockUnknownBarcodeBehavior.ask,
    this.rapidScanAutoIncrement = true,
    this.rapidScanDefaultUnit = StockCountUnitLevel.main,
    this.allowZeroExpectedItems = true,
    this.allowNegativeExpectedItems = true,
    this.defaultBlindCountMode = false,
    this.supervisorPinHash,
  });

  factory StockCountSettings.fromJson(Map<String, Object?> json) {
    final unitRaw = json['rapidScanDefaultUnit']?.toString().trim();
    final unit = switch (unitRaw) {
      'sub' => StockCountUnitLevel.sub,
      'analytical' => StockCountUnitLevel.analytical,
      _ => StockCountUnitLevel.main,
    };
    final rawPin = json['supervisorPinHash']?.toString().trim() ?? '';
    final pinHash = rawPin.isEmpty
        ? null
        : (rawPin.startsWith(_pinHashPrefix)
              ? rawPin
              : hashSupervisorPin(rawPin));
    return StockCountSettings(
      matchedBarcodeBehavior: StockMatchedBarcodeBehavior.fromName(
        json['matchedBarcodeBehavior'],
      ),
      unknownBarcodeBehavior: StockUnknownBarcodeBehavior.fromName(
        json['unknownBarcodeBehavior'],
      ),
      rapidScanAutoIncrement: _parseBool(json['rapidScanAutoIncrement'], true),
      rapidScanDefaultUnit: unit,
      allowZeroExpectedItems: _parseBool(
        json['allowZeroExpectedItems'],
        true,
      ),
      allowNegativeExpectedItems: _parseBool(
        json['allowNegativeExpectedItems'],
        true,
      ),
      defaultBlindCountMode: _parseBool(
        json['defaultBlindCountMode'],
        false,
      ),
      supervisorPinHash: pinHash,
    );
  }

  static const String _pinHashPrefix = 'pin_v1:';

  /// Produces a salted non-reversible hash for a supervisor PIN.
  static String hashSupervisorPin(String pin) {
    final normalized = pin.trim();
    if (normalized.isEmpty) return '';
    final bytes = utf8.encode('stock_count_blind_salt:$normalized');
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (var round = 0; round < 64; round++) {
      for (final b in bytes) {
        h1 = ((h1 ^ b) * 0x01000193) & 0xffffffff;
        h2 = ((h2 + b + round) * 0x85ebca6b) & 0xffffffff;
      }
    }
    return '$_pinHashPrefix${h1.toRadixString(16).padLeft(8, '0')}'
        '${h2.toRadixString(16).padLeft(8, '0')}';
  }

  /// Verifies [pin] against [storedHash] (accepts hashed or legacy raw).
  static bool verifySupervisorPin(String pin, String? storedHash) {
    if (storedHash == null || storedHash.isEmpty) return true;
    final candidate = pin.trim();
    if (candidate.isEmpty) return false;
    if (storedHash.startsWith(_pinHashPrefix)) {
      return hashSupervisorPin(candidate) == storedHash;
    }
    return candidate == storedHash;
  }

  /// Optional settings resolver wired by host apps (e.g. from `core_settings`).
  static StockCountSettings Function()? settingsResolver;

  /// Returns the active settings or safe defaults if no resolver is wired.
  // ignore: prefer_constructors_over_static_methods
  static StockCountSettings get current =>
      settingsResolver?.call() ?? const StockCountSettings();

  /// How matched barcodes are handled on scan (add +1 or open item details).
  final StockMatchedBarcodeBehavior matchedBarcodeBehavior;

  /// How unknown barcodes are handled across session and rapid-scan screens.
  final StockUnknownBarcodeBehavior unknownBarcodeBehavior;

  /// Whether rapid scan automatically increments counted quantity by +1.
  final bool rapidScanAutoIncrement;

  /// Default packaging unit incremented during rapid scan.
  final StockCountUnitLevel rapidScanDefaultUnit;

  /// Whether items with zero expected book balance are imported and shown.
  final bool allowZeroExpectedItems;

  /// Whether items with negative expected book balance are imported and shown.
  final bool allowNegativeExpectedItems;

  /// Whether new stock count sessions default to Blind Count mode.
  final bool defaultBlindCountMode;

  /// Optional hashed supervisor PIN protecting blind mode and variance exports.
  final String? supervisorPinHash;

  Map<String, Object?> toJson() => <String, Object?>{
    'matchedBarcodeBehavior': matchedBarcodeBehavior.toStorageValue(),
    'unknownBarcodeBehavior': unknownBarcodeBehavior.toStorageValue(),
    'rapidScanAutoIncrement': rapidScanAutoIncrement,
    'rapidScanDefaultUnit': rapidScanDefaultUnit.name,
    'allowZeroExpectedItems': allowZeroExpectedItems,
    'allowNegativeExpectedItems': allowNegativeExpectedItems,
    'defaultBlindCountMode': defaultBlindCountMode,
    if (supervisorPinHash != null) 'supervisorPinHash': supervisorPinHash,
  };

  StockCountSettings copyWith({
    StockMatchedBarcodeBehavior? matchedBarcodeBehavior,
    StockUnknownBarcodeBehavior? unknownBarcodeBehavior,
    bool? rapidScanAutoIncrement,
    StockCountUnitLevel? rapidScanDefaultUnit,
    bool? allowZeroExpectedItems,
    bool? allowNegativeExpectedItems,
    bool? defaultBlindCountMode,
    String? supervisorPinHash,
  }) {
    return StockCountSettings(
      matchedBarcodeBehavior:
          matchedBarcodeBehavior ?? this.matchedBarcodeBehavior,
      unknownBarcodeBehavior:
          unknownBarcodeBehavior ?? this.unknownBarcodeBehavior,
      rapidScanAutoIncrement:
          rapidScanAutoIncrement ?? this.rapidScanAutoIncrement,
      rapidScanDefaultUnit: rapidScanDefaultUnit ?? this.rapidScanDefaultUnit,
      allowZeroExpectedItems:
          allowZeroExpectedItems ?? this.allowZeroExpectedItems,
      allowNegativeExpectedItems:
          allowNegativeExpectedItems ?? this.allowNegativeExpectedItems,
      defaultBlindCountMode:
          defaultBlindCountMode ?? this.defaultBlindCountMode,
      supervisorPinHash: supervisorPinHash ?? this.supervisorPinHash,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StockCountSettings &&
          matchedBarcodeBehavior == other.matchedBarcodeBehavior &&
          unknownBarcodeBehavior == other.unknownBarcodeBehavior &&
          rapidScanAutoIncrement == other.rapidScanAutoIncrement &&
          rapidScanDefaultUnit == other.rapidScanDefaultUnit &&
          allowZeroExpectedItems == other.allowZeroExpectedItems &&
          allowNegativeExpectedItems == other.allowNegativeExpectedItems &&
          defaultBlindCountMode == other.defaultBlindCountMode &&
          supervisorPinHash == other.supervisorPinHash;

  @override
  int get hashCode => Object.hash(
    matchedBarcodeBehavior,
    unknownBarcodeBehavior,
    rapidScanAutoIncrement,
    rapidScanDefaultUnit,
    allowZeroExpectedItems,
    allowNegativeExpectedItems,
    defaultBlindCountMode,
    supervisorPinHash,
  );

  static bool _parseBool(Object? value, bool fallback) {
    if (value is bool) return value;
    if (value is String) {
      if (value.toLowerCase() == 'true') return true;
      if (value.toLowerCase() == 'false') return false;
    }
    return fallback;
  }
}
