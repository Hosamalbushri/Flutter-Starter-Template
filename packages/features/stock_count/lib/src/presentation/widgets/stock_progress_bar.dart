import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Rounded linear progress bar styled with `app_ui` tokens.
class StockProgressBar extends StatelessWidget {
  const StockProgressBar({
    super.key,
    required this.value,
    this.color,
    this.minHeight = 6,
  });

  final double value;
  final Color? color;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: minHeight,
        backgroundColor: scheme.surfaceContainerHighest,
        color: color,
      ),
    );
  }
}
