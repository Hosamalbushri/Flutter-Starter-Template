import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Shared elevated thumb-zone bottom bar container for contextual actions,
/// scan docks, and quick-mode footers.
class StockBottomDock extends StatelessWidget {
  const StockBottomDock({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Material(
      elevation: 4,
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}
