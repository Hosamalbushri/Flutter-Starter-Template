import 'package:flutter/foundation.dart';

/// Immutable UI state for the core_settings screen.
@immutable
class CoreSettingsState {
  const CoreSettingsState({this.isReady = false});

  /// Whether the screen has finished its initial load.
  final bool isReady;

  CoreSettingsState copyWith({bool? isReady}) =>
      CoreSettingsState(isReady: isReady ?? this.isReady);

  @override
  bool operator ==(Object other) =>
      other is CoreSettingsState && other.isReady == isReady;

  @override
  int get hashCode => isReady.hashCode;
}
