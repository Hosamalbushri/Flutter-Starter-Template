import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import 'stock_unit_breakdown_view.dart';

/// POS-style spotlight card for the active / most recently counted item,
/// offering 48dp+ one-tap quantity controls and tabular number alignment.
class QuickCountSpotlightCard extends StatelessWidget {
  const QuickCountSpotlightCard({
    super.key,
    required this.item,
    required this.activeUnit,
    this.isBlindMode = false,
    required this.onAdjust,
    required this.onMatchExpected,
    required this.onEdit,
  });

  final StockCountItem item;
  final StockCountUnitLevel activeUnit;
  final bool isBlindMode;
  final ValueChanged<int> onAdjust;
  final VoidCallback onMatchExpected;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = isBlindMode
        ? (item.isCounted ? scheme.primary : scheme.outline)
        : switch (item.varianceKind) {
            StockVarianceKind.matched => context.semanticColors.success,
            StockVarianceKind.surplus => scheme.tertiary,
            StockVarianceKind.shortage => scheme.error,
            StockVarianceKind.uncounted => scheme.outline,
          };
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Text(
                    l10n.stockCountLastScanned,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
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
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              children: [
                Text(
                  item.sku,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Wrap(
                  spacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${l10n.stockCountCountedQty}: '
                      '${formatLabeledBreakdown(context, item, item.countedBreakdown)}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (!isBlindMode)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                        child: Text(
                          '${l10n.stockCountExpectedQty}: '
                          '${formatLabeledBreakdown(context, item, item.expectedBreakdown, includeFactors: true)}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final useTwoRows =
                  constraints.maxWidth < 310 || textScale > 1.15;
              const compactBtnStyle = ButtonStyle(
                padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                ),
                minimumSize: WidgetStatePropertyAll(
                  Size(0, kMinInteractiveDimension),
                ),
              );

              final minusButton = SizedBox(
                height: kMinInteractiveDimension,
                child: OutlinedButton(
                  style: compactBtnStyle,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onAdjust(-1);
                  },
                  child: const Text(
                    '-1',
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              );

              final plusOneButton = SizedBox(
                height: kMinInteractiveDimension,
                child: FilledButton(
                  style: compactBtnStyle,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onAdjust(1);
                  },
                  child: const Text(
                    '+1',
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              );

              final plusFiveButton = SizedBox(
                height: kMinInteractiveDimension,
                child: FilledButton.tonal(
                  style: compactBtnStyle,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onAdjust(5);
                  },
                  child: const Text(
                    '+5',
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              );

              if (useTwoRows) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(child: minusButton),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: plusOneButton),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: plusFiveButton),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        if (!isBlindMode) ...[
                          Expanded(
                            child: SizedBox(
                              height: kMinInteractiveDimension,
                              child: FilledButton.tonalIcon(
                                style: compactBtnStyle,
                                onPressed: () {
                                  HapticFeedback.mediumImpact();
                                  onMatchExpected();
                                },
                                icon: const FaIcon(
                                  FontAwesomeIcons.checkDouble,
                                  size: AppIconSize.sm,
                                ),
                                label: Text(
                                  l10n.stockCountMatchExpected,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Expanded(
                          child: SizedBox(
                            height: kMinInteractiveDimension,
                            child: OutlinedButton.icon(
                              style: compactBtnStyle,
                              onPressed: onEdit,
                              icon: const FaIcon(
                                FontAwesomeIcons.sliders,
                                size: AppIconSize.sm,
                              ),
                              label: Text(
                                l10n.stockCountEditCountLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: minusButton),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: plusOneButton),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: plusFiveButton),
                  const SizedBox(width: AppSpacing.sm),
                  if (!isBlindMode) ...[
                    SizedBox(
                      width: kMinInteractiveDimension,
                      height: kMinInteractiveDimension,
                      child: IconButton.filledTonal(
                        tooltip: l10n.stockCountMatchExpected,
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          onMatchExpected();
                        },
                        icon: const FaIcon(
                          FontAwesomeIcons.checkDouble,
                          size: AppIconSize.md,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  SizedBox(
                    width: kMinInteractiveDimension,
                    height: kMinInteractiveDimension,
                    child: IconButton.outlined(
                      tooltip: l10n.stockCountEditCountLabel,
                      onPressed: onEdit,
                      icon: const FaIcon(
                        FontAwesomeIcons.sliders,
                        size: AppIconSize.md,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
