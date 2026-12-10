import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';

class StockCountItemTile extends StatelessWidget {
  const StockCountItemTile({
    super.key,
    required this.item,
    required this.isReadOnly,
    required this.isHighlighted,
    required this.onIncrement,
    required this.onDecrement,
    required this.onMatchExpected,
    required this.onEdit,
  });

  final StockCountItem item;
  final bool isReadOnly;
  final bool isHighlighted;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onMatchExpected;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final variance = item.varianceBreakdown;
    final varianceTotal = item.varianceTotalUnits;
    final statusColor = switch (item.varianceKind) {
      StockVarianceKind.uncounted => scheme.outline,
      StockVarianceKind.matched => context.semanticColors.success,
      StockVarianceKind.surplus => scheme.primary,
      StockVarianceKind.shortage => scheme.error,
    };

    final varianceText = _formatSignedBreakdown(varianceTotal, variance);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: isHighlighted
            ? Border.all(color: scheme.primary, width: 2)
            : null,
      ),
      child: AppCard(
        onTap: isReadOnly ? null : onEdit,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                '${l10n.stockCountItemSku}: ${item.sku} · '
                                '${l10n.stockCountItemBarcode}: '
                                '${item.barcode}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            varianceText,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${l10n.stockCountExpectedQty}: '
                                '${item.expectedBreakdown.formatCompact()}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (item.subUnitFactor > 1 ||
                                  item.analyticalUnitFactor > 1)
                                Text(
                                  '1:${item.subUnitFactor}:'
                                  '${item.analyticalUnitFactor}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.outline,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!isReadOnly) ...[
                          if (item.varianceKind != StockVarianceKind.matched)
                            IconButton(
                              onPressed: onMatchExpected,
                              tooltip: l10n.stockCountMatchExpected,
                              icon: const Icon(
                                Icons.done_all_rounded,
                                size: 18,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          Container(
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(
                                AppRadius.full,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: item.countedTotalUnits > 0
                                      ? onDecrement
                                      : null,
                                  icon: const Icon(
                                    Icons.remove_rounded,
                                    size: 18,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  child: Text(
                                    item.countedBreakdown.formatCompact(),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: onIncrement,
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ),
                        ] else
                          Text(
                            '${l10n.stockCountCountedQty}: '
                            '${item.countedBreakdown.formatCompact()}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatSignedBreakdown(int total, StockQuantityBreakdown b) {
    if (total == 0) return '0 / 0 / 0';
    final prefix = total > 0 ? '+' : '-';
    return '$prefix${b.main.abs()} / ${b.sub.abs()} / ${b.analytical.abs()}';
  }
}
