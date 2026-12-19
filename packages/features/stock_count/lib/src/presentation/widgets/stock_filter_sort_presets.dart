import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_settings.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import 'stock_search_filter_bar.dart';

/// Builds the standard filter chip list for both session and quick-count
/// screens, respecting Blind Count mode and zero/negative settings.
List<StockFilterChipItem<StockCountFilter>> buildStockCountFilterChips(
  BuildContext context, {
  required int visibleTotalItems,
  required int countedItems,
  required int surplusItems,
  required int shortageItems,
  required int matchedItems,
  required int zeroExpectedItems,
  required int negativeExpectedItems,
  required bool isBlindCount,
}) {
  final l10n = context.l10n;
  final scheme = context.colorScheme;
  final isRtl = Directionality.of(context) == TextDirection.rtl;
  final settings = StockCountSettings.current;

  return [
    StockFilterChipItem(
      value: StockCountFilter.all,
      label: l10n.stockCountFilterAll,
      count: visibleTotalItems,
    ),
    StockFilterChipItem(
      value: StockCountFilter.uncounted,
      label: l10n.stockCountFilterUncounted,
      count: (visibleTotalItems - countedItems).clamp(0, visibleTotalItems),
      accentColor: scheme.outline,
    ),
    if (isBlindCount)
      StockFilterChipItem(
        value: StockCountFilter.counted,
        label: isRtl ? 'مجرود' : 'Counted',
        count: countedItems,
        accentColor: scheme.primary,
      ),
    if (!isBlindCount) ...[
      StockFilterChipItem(
        value: StockCountFilter.surplus,
        label: l10n.inventoryStatusOverage,
        count: surplusItems,
        accentColor: scheme.primary,
      ),
      StockFilterChipItem(
        value: StockCountFilter.shortage,
        label: l10n.inventoryStatusShortage,
        count: shortageItems,
        accentColor: scheme.error,
      ),
      StockFilterChipItem(
        value: StockCountFilter.matched,
        label: l10n.stockCountFilterMatched,
        count: matchedItems,
        accentColor: context.semanticColors.success,
      ),
      if (settings.allowZeroExpectedItems)
        StockFilterChipItem(
          value: StockCountFilter.zeroExpected,
          label: isRtl ? 'صفري' : 'Zero',
          count: zeroExpectedItems,
          accentColor: scheme.secondary,
        ),
      if (settings.allowNegativeExpectedItems)
        StockFilterChipItem(
          value: StockCountFilter.negativeExpected,
          label: isRtl ? 'سالب' : 'Negative',
          count: negativeExpectedItems,
          accentColor: scheme.error,
        ),
    ],
  ];
}

/// Builds the standard sort options for both session and quick-count screens,
/// omitting variance sorting in Blind Count mode.
List<StockSortOption<StockItemsSort>> buildStockCountSortOptions(
  BuildContext context, {
  required bool isBlindCount,
}) {
  final l10n = context.l10n;
  return [
    StockSortOption(
      value: StockItemsSort.nameAsc,
      label: l10n.stockCountSortNameAsc,
      icon: FontAwesomeIcons.arrowDownAZ,
    ),
    StockSortOption(
      value: StockItemsSort.uncountedFirst,
      label: l10n.stockCountSortUncountedFirst,
      icon: FontAwesomeIcons.listCheck,
    ),
    if (!isBlindCount)
      StockSortOption(
        value: StockItemsSort.varianceDesc,
        label: l10n.stockCountSortVarianceDesc,
        icon: FontAwesomeIcons.triangleExclamation,
      ),
    StockSortOption(
      value: StockItemsSort.updatedDesc,
      label: l10n.stockCountSortRecent,
      icon: FontAwesomeIcons.clock,
    ),
  ];
}
