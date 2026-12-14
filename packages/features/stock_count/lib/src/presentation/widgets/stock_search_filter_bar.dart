import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';

@immutable
class StockFilterChipItem<F> {
  const StockFilterChipItem({
    required this.value,
    required this.label,
    this.count,
    this.icon,
    this.accentColor,
    this.semanticLabel,
  });

  final F value;
  final String label;
  final int? count;
  final FaIconData? icon;
  final Color? accentColor;
  final String? semanticLabel;
}

@immutable
class StockSortOption<S> {
  const StockSortOption({
    required this.value,
    required this.label,
    required this.icon,
    this.shortLabel,
  });

  final S value;
  final String label;
  final FaIconData icon;
  final String? shortLabel;
}

/// Unified, high-performance search + filter pills + sort toolbar
/// reusable across sessions, detail, quick-count, and comparison screens.
class StockSearchFilterBar<F, S> extends StatelessWidget {
  const StockSearchFilterBar({
    super.key,
    required this.searchController,
    required this.searchHint,
    required this.onSearchChanged,
    required this.onSearchClear,
    this.searchFocusNode,
    this.searchLabel,
    this.clearTooltip,
    this.collapsibleSearch = false,
    this.collapseSearchListenable,
    this.searchScope,
    this.onSearchScopeChanged,
    this.filters = const [],
    this.selectedFilter,
    this.defaultFilter,
    this.onFilterChanged,
    this.sortOptions = const [],
    this.selectedSort,
    this.defaultSort,
    this.onSortChanged,
    this.trailingAction,
    this.resultsCountText,
    this.onResetAll,
    this.showActiveSummary = true,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      AppSpacing.xs,
    ),
  });

  final TextEditingController searchController;
  final String searchHint;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchClear;
  final FocusNode? searchFocusNode;
  final String? searchLabel;
  final String? clearTooltip;
  final bool collapsibleSearch;
  final Listenable? collapseSearchListenable;
  final StockSearchScope? searchScope;
  final ValueChanged<StockSearchScope>? onSearchScopeChanged;

  final List<StockFilterChipItem<F>> filters;
  final F? selectedFilter;
  final F? defaultFilter;
  final ValueChanged<F>? onFilterChanged;

  final List<StockSortOption<S>> sortOptions;
  final S? selectedSort;
  final S? defaultSort;
  final ValueChanged<S>? onSortChanged;

  final Widget? trailingAction;
  final String? resultsCountText;
  final VoidCallback? onResetAll;
  final bool showActiveSummary;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final effectiveClearTooltip =
        clearTooltip ?? MaterialLocalizations.of(context).closeButtonTooltip;

    final Widget? scopeBar =
        (searchScope != null && onSearchScopeChanged != null)
        ? _SearchScopeSegmentedStrip(
            selected: searchScope!,
            onChanged: onSearchScopeChanged!,
            labels: <StockSearchScope, String>{
              StockSearchScope.all: l10n.stockCountFilterAll,
              StockSearchScope.name: l10n.stockCountItemName,
              StockSearchScope.sku: l10n.stockCountItemSku,
              StockSearchScope.barcode: l10n.stockCountItemBarcode,
            },
          )
        : null;

    return AppSearchFilterBar<F, S>(
      searchController: searchController,
      searchFocusNode: searchFocusNode,
      searchLabel: searchLabel,
      searchHint: searchHint,
      clearTooltip: effectiveClearTooltip,
      collapsibleSearch: collapsibleSearch,
      collapseSearchListenable: collapseSearchListenable,
      searchScopeWidget: scopeBar,
      onSearchChanged: onSearchChanged,
      onSearchClear: onSearchClear,
      filters: [
        for (final item in filters)
          AppFilterItem<F>(
            value: item.value,
            label: item.label,
            count: item.count,
            icon: item.icon,
            accentColor: item.accentColor,
            semanticLabel: item.semanticLabel,
          ),
      ],
      selectedFilter: selectedFilter,
      defaultFilter: defaultFilter,
      onFilterChanged: onFilterChanged,
      sortOptions: [
        for (final opt in sortOptions)
          AppSortOption<S>(
            value: opt.value,
            label: opt.label,
            icon: opt.icon,
            shortLabel: opt.shortLabel,
          ),
      ],
      selectedSort: selectedSort,
      defaultSort: defaultSort,
      onSortChanged: onSortChanged,
      sortTooltip: l10n.stockCountSortBy,
      trailingAction: trailingAction,
      resultsCountText: resultsCountText,
      resetLabel: l10n.stockCountResetFilters,
      onResetAll: onResetAll,
      showActiveSummary: showActiveSummary,
      padding: padding,
    );
  }
}

class _SearchScopeSegmentedStrip extends StatelessWidget {
  const _SearchScopeSegmentedStrip({
    required this.selected,
    required this.onChanged,
    required this.labels,
  });

  final StockSearchScope selected;
  final ValueChanged<StockSearchScope> onChanged;
  final Map<StockSearchScope, String> labels;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final entries = labels.entries.toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        children: [
          for (final entry in entries)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(entry.key),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xs + 1,
                  ),
                  decoration: BoxDecoration(
                    color: entry.key == selected
                        ? scheme.surface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: entry.key == selected
                        ? [
                            BoxShadow(
                              color: scheme.shadow.withValues(alpha: 0.06),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    entry.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(context.textTheme)?.copyWith(
                      color: entry.key == selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      fontWeight: entry.key == selected
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
