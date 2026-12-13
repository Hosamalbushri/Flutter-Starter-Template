import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Compact rounded status badge styled with `app_ui` tokens and tabular figures.
class StockStatusBadge extends StatelessWidget {
  const StockStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.borderRadius = AppRadius.full,
  });

  final String label;
  final Color color;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
