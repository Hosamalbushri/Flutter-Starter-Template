import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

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

    return AppSearchFilterBar<F, S>(
      searchController: searchController,
      searchFocusNode: searchFocusNode,
      searchLabel: searchLabel,
      searchHint: searchHint,
      clearTooltip: effectiveClearTooltip,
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
