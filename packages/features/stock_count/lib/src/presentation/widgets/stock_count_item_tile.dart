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
    required this.onIncrement,
    required this.onDecrement,
    required this.onEdit,
  });

  final StockCountItem item;
  final bool isReadOnly;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final variance = item.varianceBreakdown;
    final varianceTotal = item.varianceTotalUnits;
    final varianceColor = switch (item.varianceKind) {
      StockVarianceKind.uncounted => theme.colorScheme.outline,
      StockVarianceKind.matched => theme.colorScheme.tertiary,
      StockVarianceKind.surplus => theme.colorScheme.primary,
      StockVarianceKind.shortage => theme.colorScheme.error,
    };

    final varianceText = _formatSignedBreakdown(varianceTotal, variance);

    return AppCard(
      onTap: isReadOnly ? null : onEdit,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${l10n.stockCountItemSku}: ${item.sku} · '
                      '${l10n.stockCountItemBarcode}: ${item.barcode}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (item.subUnitFactor > 1 ||
                        item.analyticalUnitFactor > 1) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${l10n.stockCountSubFactor}: ${item.subUnitFactor} · '
                        '${l10n.stockCountAnalyticalFactor}: '
                        '${item.analyticalUnitFactor}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: varianceColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '${l10n.stockCountVariance}: $varianceText',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: varianceColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l10n.stockCountExpectedQty}: '
                  '${item.expectedBreakdown.formatCompact()}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (!isReadOnly)
                IconButton(
                  onPressed: item.countedBreakdown.main > 0
                      ? onDecrement
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                  visualDensity: VisualDensity.compact,
                ),
              Text(
                '${l10n.stockCountCountedQty}: '
                '${item.countedBreakdown.formatCompact()}',
                style: theme.textTheme.titleSmall,
              ),
              if (!isReadOnly)
                IconButton(
                  onPressed: onIncrement,
                  icon: const Icon(Icons.add_circle_outline),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSignedBreakdown(int total, StockQuantityBreakdown b) {
    if (total == 0) return '0 / 0 / 0';
    final prefix = total > 0 ? '+' : '-';
    return '$prefix${b.main.abs()} / ${b.sub.abs()} / ${b.analytical.abs()}';
  }
}
