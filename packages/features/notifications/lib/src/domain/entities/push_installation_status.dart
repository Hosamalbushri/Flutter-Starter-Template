import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Supported push notification platforms accepted by the backend.
enum PushPlatform {
  android('android'),
  ios('ios');

  const PushPlatform(this.wireValue);

  /// Exact JSON wire value expected by `/api/push/installation`.
  final String wireValue;

  /// Resolves [PushPlatform] from the current runtime platform.
  ///
  /// Throws [UnsupportedError] on non-mobile platforms (web, desktop).
  static PushPlatform current() {
    if (kIsWeb) {
      throw UnsupportedError('Push installations are not supported on web.');
    }
    return fromOperatingSystem(Platform.operatingSystem);
  }

  /// Resolves [PushPlatform] from an operating system name (`android`, `ios`).
  ///
  /// Throws [UnsupportedError] for any other operating system.
  @visibleForTesting
  static PushPlatform fromOperatingSystem(String os) => switch (os) {
    'android' => PushPlatform.android,
    'ios' => PushPlatform.ios,
    _ => throw UnsupportedError('Unsupported push platform: $os'),
  };

  /// Parses a wire-format platform string returned by the backend.
  static PushPlatform fromWire(String value) => switch (value) {
    'android' => PushPlatform.android,
    'ios' => PushPlatform.ios,
    _ => throw FormatException('Unknown push platform: $value'),
  };
}

/// Server-confirmed push installation status for the authenticated account.
@immutable
class PushInstallationStatus {
  const PushInstallationStatus({
    required this.installationId,
    required this.platform,
    required this.isActive,
  });

  final String installationId;
  final PushPlatform platform;
  final bool isActive;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PushInstallationStatus &&
          runtimeType == other.runtimeType &&
          installationId == other.installationId &&
          platform == other.platform &&
          isActive == other.isActive;

  @override
  int get hashCode => Object.hash(installationId, platform, isActive);
}
