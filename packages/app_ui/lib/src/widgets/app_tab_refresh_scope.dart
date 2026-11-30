import 'package:flutter/widgets.dart';

/// Semantic identifiers for top-level shell tabs.
enum AppShellTab {
  home,
  bookmarks,
  profile,
}

/// Broadcasts [AppShellTab] selection events to descendant tab screens so
/// persistent `IndexedStack` branches can refresh when tapped.
class AppTabRefreshScope extends InheritedWidget {
  const AppTabRefreshScope({
    super.key,
    required this.onTabSelected,
    required super.child,
  });

  /// Stream emitting the [AppShellTab] whenever a shell destination is tapped.
  final Stream<AppShellTab> onTabSelected;

  /// Returns the [onTabSelected] stream without registering a build dependency,
  /// or `null` if no [AppTabRefreshScope] ancestor is present.
  static Stream<AppShellTab>? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<AppTabRefreshScope>()
        ?.onTabSelected;
  }

  @override
  bool updateShouldNotify(AppTabRefreshScope oldWidget) =>
      onTabSelected != oldWidget.onTabSelected;
}
