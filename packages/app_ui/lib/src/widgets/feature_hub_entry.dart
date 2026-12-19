import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Descriptor contributed by a feature package so it appears in the fixed
/// Workspace Hub tab without coupling the host shell to feature code.
@immutable
class FeatureHubEntry {
  const FeatureHubEntry({
    required this.id,
    required this.icon,
    required this.titleBuilder,
    this.subtitleBuilder,
    this.routePath,
    this.onTap,
    this.contentBuilder,
    this.badgeCount,
    this.order = 100,
  }) : assert(
         routePath != null || onTap != null || contentBuilder != null,
         'Provide routePath, onTap, or contentBuilder.',
       );

  /// Stable unique identifier (e.g. `'bookmarks'`, `'barcode_qr'`).
  final String id;

  /// Leading icon shown on the hub card and optional embedded tab.
  final IconData icon;

  /// Localized title for the card/tab.
  final String Function(BuildContext context) titleBuilder;

  /// Optional localized subtitle shown on the hub card.
  final String Function(BuildContext context)? subtitleBuilder;

  /// Optional GoRouter path pushed when the card is tapped.
  final String? routePath;

  /// Optional custom tap callback (takes precedence over [routePath]).
  final void Function(BuildContext context)? onTap;

  /// Optional embedded tab content. When non-null, the hub renders an
  /// additional tab for this feature alongside the main cards overview.
  final WidgetBuilder? contentBuilder;

  /// Optional live badge count displayed on the hub card.
  final ValueListenable<int>? badgeCount;

  /// Relative sort order (lower numbers appear first).
  final int order;
}
