import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_session.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';

class StockCountSummaryHeader extends StatelessWidget {
  const StockCountSummaryHeader({
    super.key,
    required this.session,
    required this.activeFilter,
    required this.onFilterSelected,
  });

  final StockCountSession session;
  final StockCountFilter activeFilter;
  final ValueChanged<StockCountFilter> onFilterSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = session.totalItems;
    final counted = session.countedItems;
    final uncounted = (total - counted).clamp(0, total);
    final progress = total == 0 ? 0.0 : (counted / total).clamp(0.0, 1.0);
    final pct = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${l10n.stockCountProgressLabel}: $pct% ($counted/$total)',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                session.warehouseName,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: '${l10n.stockCountFilterAll} ($total)',
                  selected: activeFilter == StockCountFilter.all,
                  color: scheme.primary,
                  onTap: () => onFilterSelected(StockCountFilter.all),
                ),
                const SizedBox(width: AppSpacing.xs),
                _FilterPill(
                  label:
                      '${l10n.stockCountFilterMatched} (${session.matchedItems})',
                  selected: activeFilter == StockCountFilter.matched,
                  color: context.semanticColors.success,
                  onTap: () => onFilterSelected(StockCountFilter.matched),
                ),
                const SizedBox(width: AppSpacing.xs),
                _FilterPill(
                  label:
                      '${l10n.stockCountFilterVariance} (${session.discrepancyItems})',
                  selected: activeFilter == StockCountFilter.variance,
                  color: scheme.error,
                  onTap: () => onFilterSelected(StockCountFilter.variance),
                ),
                const SizedBox(width: AppSpacing.xs),
                _FilterPill(
                  label: '${l10n.stockCountFilterUncounted} ($uncounted)',
                  selected: activeFilter == StockCountFilter.uncounted,
                  color: scheme.outline,
                  onTap: () => onFilterSelected(StockCountFilter.uncounted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.6,
                ),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: selected ? color : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? color : theme.colorScheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
