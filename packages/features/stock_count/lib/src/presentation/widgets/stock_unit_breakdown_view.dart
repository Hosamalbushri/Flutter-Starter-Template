import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';

/// Displays an item's 3-tier packaging structure (Main / Sub / Analytical)
/// with explicit conversion factors and tabular rows for Book vs. Counted
/// quantities—eliminating cryptic `0 / 0 / 0` strings.
class StockUnitMatrix extends StatelessWidget {
  const StockUnitMatrix({
    super.key,
    required this.item,
    required this.statusColor,
    this.isBlindMode = false,
  });

  final StockCountItem item;
  final Color statusColor;
  final bool isBlindMode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final mainLabel = isRtl ? 'رئيسية' : 'Main';
    final subLabel = isRtl ? 'فرعية' : 'Sub';
    final analyticalLabel = isRtl ? 'تحليلية' : 'Analyt.';

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: Tier names + conversion factors
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xs + 2,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    item.unit.trim().isNotEmpty
                        ? item.unit
                        : (isRtl ? 'الوحدة' : 'Unit'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.outline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _TierHeaderCell(label: mainLabel, factor: 1, scheme: scheme),
                if (item.hasSubUnit)
                  _TierHeaderCell(
                    label: subLabel,
                    factor: item.subUnitFactor,
                    scheme: scheme,
                  ),
                if (item.hasAnalyticalUnit)
                  _TierHeaderCell(
                    label: analyticalLabel,
                    factor: item.analyticalUnitFactor,
                    scheme: scheme,
                  ),
              ],
            ),
          ),
          if (!isBlindMode) ...[
            Divider(
              height: 1,
              thickness: AppBorderWidth.hairline,
              color: scheme.outlineVariant.withValues(alpha: 0.4),
            ),
            // Row 1: Book / Expected quantities
            _BreakdownRow(
              icon: FontAwesomeIcons.bookOpen,
              label: l10n.stockCountExpectedQty,
              breakdown: item.expectedBreakdown,
              showSub: item.hasSubUnit,
              showAnalytical: item.hasAnalyticalUnit,
              backgroundColor: scheme.surfaceContainerHigh.withValues(
                alpha: 0.55,
              ),
              labelColor: scheme.onSurfaceVariant,
              valueColor: scheme.onSurface,
            ),
          ],
          Divider(
            height: 1,
            thickness: AppBorderWidth.hairline,
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
          // Row 2: Actual / Counted quantities
          _BreakdownRow(
            icon: FontAwesomeIcons.clipboardCheck,
            label: l10n.stockCountCountedQty,
            breakdown: item.countedBreakdown,
            showSub: item.hasSubUnit,
            showAnalytical: item.hasAnalyticalUnit,
            backgroundColor: statusColor.withValues(alpha: 0.08),
            labelColor: statusColor,
            valueColor: item.isCounted ? statusColor : scheme.onSurface,
            isBold: true,
          ),
        ],
      ),
    );
  }
}

class _TierHeaderCell extends StatelessWidget {
  const _TierHeaderCell({
    required this.label,
    required this.factor,
    required this.scheme,
  });

  final String label;
  final int factor;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      flex: 3,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (factor > 1) ...[
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '×$factor',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.icon,
    required this.label,
    required this.breakdown,
    required this.showSub,
    required this.showAnalytical,
    required this.backgroundColor,
    required this.labelColor,
    required this.valueColor,
    this.isBold = false,
  });

  final FaIconData icon;
  final String label;
  final StockQuantityBreakdown breakdown;
  final bool showSub;
  final bool showAnalytical;
  final Color backgroundColor;
  final Color labelColor;
  final Color valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = theme.textTheme.titleSmall?.copyWith(
      color: valueColor,
      fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Container(
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs + 2,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Row(
              children: [
                FaIcon(icon, size: 11, color: labelColor),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: labelColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '${breakdown.main}',
              textAlign: TextAlign.center,
              style: valueStyle,
            ),
          ),
          if (showSub)
            Expanded(
              flex: 3,
              child: Text(
                '${breakdown.sub}',
                textAlign: TextAlign.center,
                style: valueStyle,
              ),
            ),
          if (showAnalytical)
            Expanded(
              flex: 3,
              child: Text(
                '${breakdown.analytical}',
                textAlign: TextAlign.center,
                style: valueStyle,
              ),
            ),
        ],
      ),
    );
  }
}

/// Formats a [StockQuantityBreakdown] with explicit tier names & factors
/// (e.g. `8 رئيسية · 4 فرعية (×12)`) instead of `8 / 4 / 0`.
String formatLabeledBreakdown(
  BuildContext context,
  StockCountItem item,
  StockQuantityBreakdown breakdown, {
  bool includeFactors = false,
}) {
  final isRtl = Directionality.of(context) == TextDirection.rtl;
  final mainName = isRtl ? 'رئيسية' : 'Main';
  final subName = isRtl ? 'فرعية' : 'Sub';
  final analyticalName = isRtl ? 'تحليلية' : 'Analyt.';

  final parts = <String>[];
  if (breakdown.main != 0 ||
      (breakdown.sub == 0 && breakdown.analytical == 0)) {
    parts.add('${breakdown.main} $mainName');
  }
  if (breakdown.sub != 0) {
    final factor = includeFactors && item.subUnitFactor > 1
        ? ' (×${item.subUnitFactor})'
        : '';
    parts.add('${breakdown.sub} $subName$factor');
  }
  if (breakdown.analytical != 0) {
    final factor = includeFactors && item.analyticalUnitFactor > 1
        ? ' (×${item.analyticalUnitFactor})'
        : '';
    parts.add('${breakdown.analytical} $analyticalName$factor');
  }
  return parts.join(' · ');
}

/// Formats a signed variance breakdown with explicit tier names
/// (e.g. `+1 رئيسية · -2 فرعية`) instead of `+1 / 2 / 0`.
String formatSignedLabeledVariance(
  BuildContext context,
  int varianceTotal,
  StockQuantityBreakdown variance,
) {
  final l10n = context.l10n;
  if (varianceTotal == 0) return l10n.stockCountMatchedLabel;
  final isRtl = Directionality.of(context) == TextDirection.rtl;
  final mainName = isRtl ? 'رئيسية' : 'Main';
  final subName = isRtl ? 'فرعية' : 'Sub';
  final analyticalName = isRtl ? 'تحليلية' : 'Analyt.';
  final sign = varianceTotal > 0 ? '+' : '-';

  final parts = <String>[];
  if (variance.main != 0) parts.add('${variance.main.abs()} $mainName');
  if (variance.sub != 0) parts.add('${variance.sub.abs()} $subName');
  if (variance.analytical != 0) {
    parts.add('${variance.analytical.abs()} $analyticalName');
  }
  return '$sign${parts.join(' · ')}';
}
