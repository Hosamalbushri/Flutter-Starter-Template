import 'package:flutter/widgets.dart';

/// Placement slot on the composable Home screen where a feature can inject
/// its widget without coupling `feature_home` to that feature.
enum HomeWidgetSlot {
  appBarAction,
  topBanner,
  quickActions,
  body,
  bottom,
}

/// Descriptor contributed by a feature package so it can inject an arbitrary
/// widget into `HomeScreen` via `FeatureModule.homeWidgets`.
@immutable
class HomeWidgetEntry {
  const HomeWidgetEntry({
    required this.id,
    required this.builder,
    this.slot = HomeWidgetSlot.body,
    this.order = 100,
    this.isVisible,
  });

  /// Stable unique identifier (e.g. `'wallet_statements_summary'`).
  final String id;

  /// Builds the widget to render inside the target [slot].
  final WidgetBuilder builder;

  /// Placement slot on the Home screen.
  final HomeWidgetSlot slot;

  /// Relative sort order within [slot] (lower numbers appear first).
  final int order;

  /// Optional runtime visibility predicate evaluated with the build context.
  final bool Function(BuildContext context)? isVisible;
}
