import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';

/// POS-style spotlight card for the active / most recently counted item,
/// offering 48dp+ one-tap quantity controls and tabular number alignment.
class QuickCountSpotlightCard extends StatelessWidget {
  const QuickCountSpotlightCard({
    super.key,
    required this.item,
    required this.activeUnit,
    required this.onAdjust,
    required this.onMatchExpected,
    required this.onEdit,
  });

  final StockCountItem item;
  final StockCountUnitLevel activeUnit;
  final ValueChanged<int> onAdjust;
  final VoidCallback onMatchExpected;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = switch (item.varianceKind) {
      StockVarianceKind.matched => context.semanticColors.success,
      StockVarianceKind.surplus => scheme.tertiary,
      StockVarianceKind.shortage => scheme.error,
      StockVarianceKind.uncounted => scheme.outline,
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: Text(
                  l10n.stockCountLastScanned,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Text(
                item.sku,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                '${l10n.stockCountCountedQty}: ${item.countedBreakdown.formatCompact()}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '/ ${item.expectedBreakdown.formatCompact()}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onAdjust(-1);
                    },
                    child: const Text(
                      '-1',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onAdjust(1);
                    },
                    child: const Text(
                      '+1',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.tonal(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onAdjust(5);
                    },
                    child: const Text(
                      '+5',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton.filledTonal(
                  tooltip: l10n.stockCountMatchExpected,
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    onMatchExpected();
                  },
                  icon: const Icon(Icons.done_all_rounded),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton.outlined(
                  tooltip: l10n.stockCountCountedQty,
                  onPressed: onEdit,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
