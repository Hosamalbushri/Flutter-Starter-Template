import 'package:flutter/widgets.dart';
import 'package:shared_contracts/shared_contracts.dart';

/// Exposes the app-wide [EntitlementsReader] to the widget tree.
///
/// Read it with `EntitlementsScope.of(context)`. Rebuild on entitlement or
/// usage changes with a `ListenableBuilder` listening to the returned reader.
class EntitlementsScope extends InheritedWidget {
  const EntitlementsScope({
    super.key,
    required this.entitlements,
    required super.child,
  });

  final EntitlementsReader entitlements;

  static EntitlementsReader of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<EntitlementsScope>();
    assert(scope != null, 'No EntitlementsScope found in context.');
    return scope!.entitlements;
  }

  /// Returns the nearest [EntitlementsReader] when one is available, or `null`.
  static EntitlementsReader? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<EntitlementsScope>()
      ?.entitlements;

  @override
  bool updateShouldNotify(EntitlementsScope oldWidget) =>
      entitlements != oldWidget.entitlements;
}
