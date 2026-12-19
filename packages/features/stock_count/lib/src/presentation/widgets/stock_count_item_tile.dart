import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import 'stock_unit_breakdown_view.dart';

class StockCountItemTile extends StatelessWidget {
  const StockCountItemTile({
    super.key,
    required this.item,
    required this.isReadOnly,
    required this.isHighlighted,
    this.isBlindMode = false,
    this.onIncrement,
    this.onDecrement,
    this.onMatchExpected,
    required this.onEdit,
  });

  final StockCountItem item;
  final bool isReadOnly;
  final bool isHighlighted;
  final bool isBlindMode;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onMatchExpected;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final variance = item.varianceBreakdown;
    final varianceTotal = item.varianceTotalUnits;
    final statusColor = isBlindMode
        ? (item.isCounted ? scheme.primary : scheme.outline)
        : switch (item.varianceKind) {
            StockVarianceKind.uncounted => scheme.outline,
            StockVarianceKind.matched => context.semanticColors.success,
            StockVarianceKind.surplus => scheme.primary,
            StockVarianceKind.shortage => scheme.error,
          };

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final varianceText = isBlindMode
        ? (item.isCounted
              ? (isRtl ? 'تم الجرد' : 'Counted')
              : l10n.stockCountFilterUncounted)
        : (item.isCounted
              ? formatSignedLabeledVariance(context, varianceTotal, variance)
              : l10n.stockCountFilterUncounted);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: isHighlighted
            ? Border.all(
                color: scheme.primary,
                width: AppBorderWidth.emphasized,
              )
            : null,
      ),
      child: AppCard(
        onTap: isReadOnly ? null : onEdit,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Stack(
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.md + 4,
              ),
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
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 148),
                        child: Container(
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  StockUnitMatrix(
                    item: item,
                    statusColor: statusColor,
                    isBlindMode: isBlindMode,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
