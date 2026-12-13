import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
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
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '1:${item.subUnitFactor}:'
                                  '${item.analyticalUnitFactor}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.outline,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (!isReadOnly)
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.end,
                            children: [
                              if (item.varianceKind !=
                                  StockVarianceKind.matched)
                                IconButton(
                                  onPressed: onMatchExpected,
                                  tooltip: l10n.stockCountMatchExpected,
                                  constraints: const BoxConstraints(
                                    minWidth: kMinInteractiveDimension,
                                    minHeight: kMinInteractiveDimension,
                                  ),
                                  icon: const FaIcon(
                                    FontAwesomeIcons.checkDouble,
                                    size: AppIconSize.sm,
                                  ),
                                ),
                              DecoratedBox(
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
                                      tooltip: l10n.stockCountDecrementLabel,
                                      constraints: const BoxConstraints(
                                        minWidth: kMinInteractiveDimension,
                                        minHeight: kMinInteractiveDimension,
                                      ),
                                      icon: const FaIcon(
                                        FontAwesomeIcons.minus,
                                        size: AppIconSize.sm,
                                      ),
                                    ),
                                    Flexible(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.xs,
                                        ),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 112,
                                          ),
                                          child: Text(
                                            item.countedBreakdown
                                                .formatCompact(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: onIncrement,
                                      tooltip: l10n.stockCountIncrementLabel,
                                      constraints: const BoxConstraints(
                                        minWidth: kMinInteractiveDimension,
                                        minHeight: kMinInteractiveDimension,
                                      ),
                                      icon: const FaIcon(
                                        FontAwesomeIcons.plus,
                                        size: AppIconSize.sm,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        else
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
                  ),
                ],
              ),
            ),
          ],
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
