import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../app_ui.dart';

/// Unified, responsive search, filter, and sort bar composed from [AppSearchField],
/// [AppFilterBar], [AppSortButton], and an animated active-criteria summary strip.
class AppSearchFilterBar<F, S> extends StatelessWidget {
  const AppSearchFilterBar({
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
    this.sortTooltip,
    this.trailingAction,
    this.resultsCountText,
    this.resetLabel,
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

  final List<AppFilterItem<F>> filters;
  final F? selectedFilter;
  final F? defaultFilter;
  final ValueChanged<F>? onFilterChanged;

  final List<AppSortOption<S>> sortOptions;
  final S? selectedSort;
  final S? defaultSort;
  final ValueChanged<S>? onSortChanged;
  final String? sortTooltip;

  final Widget? trailingAction;
  final String? resultsCountText;
  final String? resetLabel;
  final VoidCallback? onResetAll;
  final bool showActiveSummary;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    final resolvedPadding = padding.resolve(textDirection);
    final horizontalPadding = EdgeInsets.only(
      left: resolvedPadding.left,
      right: resolvedPadding.right,
    );

    final hasFilterBar =
        filters.isNotEmpty && selectedFilter != null && onFilterChanged != null;
    final hasSortButton =
        sortOptions.isNotEmpty && selectedSort != null && onSortChanged != null;

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppBreakpoints.medium;

          return Padding(
            padding: EdgeInsets.only(
              top: resolvedPadding.top,
              bottom: resolvedPadding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: horizontalPadding,
                  child: Row(
                    children: [
                      Expanded(
                        child: AppSearchField(
                          controller: searchController,
                          focusNode: searchFocusNode,
                          label: searchLabel,
                          hint: searchHint,
                          clearTooltip: clearTooltip,
                          debounceDuration: null,
                          onChanged: onSearchChanged,
                          onClear: onSearchClear,
                        ),
                      ),
                      if (trailingAction != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: kMinInteractiveDimension,
                            minHeight: kMinInteractiveDimension,
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: trailingAction,
                          ),
                        ),
                      ],
                      if (hasSortButton) ...[
                        const SizedBox(width: AppSpacing.sm),
                        AppSortButton<S>(
                          options: sortOptions,
                          selectedValue: selectedSort as S,
                          defaultValue: defaultSort,
                          onChanged: onSortChanged!,
                          tooltip: sortTooltip,
                          showLabel: isWide,
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasFilterBar) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppFilterBar<F>(
                    items: filters,
                    selectedValue: selectedFilter as F,
                    onChanged: onFilterChanged!,
                    padding: horizontalPadding,
                  ),
                ],
                if (showActiveSummary)
                  _ActiveSummaryStrip<F, S>(
                    searchController: searchController,
                    filters: filters,
                    selectedFilter: selectedFilter,
                    defaultFilter: defaultFilter,
                    onFilterChanged: onFilterChanged,
                    sortOptions: sortOptions,
                    selectedSort: selectedSort,
                    defaultSort: defaultSort,
                    onSortChanged: onSortChanged,
                    onSearchClear: onSearchClear,
                    isWide: isWide,
                    resultsCountText: resultsCountText,
                    resetLabel: resetLabel,
                    onResetAll: onResetAll,
                    horizontalPadding: horizontalPadding,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActiveSummaryStrip<F, S> extends StatefulWidget {
  const _ActiveSummaryStrip({
    required this.searchController,
    required this.filters,
    required this.selectedFilter,
    required this.defaultFilter,
    required this.onFilterChanged,
    required this.sortOptions,
    required this.selectedSort,
    required this.defaultSort,
    required this.onSortChanged,
    required this.onSearchClear,
    required this.isWide,
    required this.resultsCountText,
    required this.resetLabel,
    required this.onResetAll,
    required this.horizontalPadding,
  });

  final TextEditingController searchController;
  final List<AppFilterItem<F>> filters;
  final F? selectedFilter;
  final F? defaultFilter;
  final ValueChanged<F>? onFilterChanged;
  final List<AppSortOption<S>> sortOptions;
  final S? selectedSort;
  final S? defaultSort;
  final ValueChanged<S>? onSortChanged;
  final VoidCallback onSearchClear;
  final bool isWide;
  final String? resultsCountText;
  final String? resetLabel;
  final VoidCallback? onResetAll;
  final EdgeInsets horizontalPadding;

  @override
  State<_ActiveSummaryStrip<F, S>> createState() =>
      _ActiveSummaryStripState<F, S>();
}

class _ActiveSummaryStripState<F, S> extends State<_ActiveSummaryStrip<F, S>> {
  late bool _hasQuery;

  @override
  void initState() {
    super.initState();
    _hasQuery = widget.searchController.text.trim().isNotEmpty;
    widget.searchController.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(_ActiveSummaryStrip<F, S> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchController != widget.searchController) {
      oldWidget.searchController.removeListener(_handleControllerChanged);
      _hasQuery = widget.searchController.text.trim().isNotEmpty;
      widget.searchController.addListener(_handleControllerChanged);
    }
  }

  void _handleControllerChanged() {
    final nextHasQuery = widget.searchController.text.trim().isNotEmpty;
    if (nextHasQuery != _hasQuery && mounted) {
      setState(() => _hasQuery = nextHasQuery);
    }
  }

  void _handleReset() {
    HapticFeedback.selectionClick();
    if (widget.onResetAll != null) {
      widget.onResetAll!();
      return;
    }
    if (widget.searchController.text.isNotEmpty) {
      widget.searchController.clear();
    }
    widget.onSearchClear();
    if (widget.defaultFilter != null &&
        widget.selectedFilter != widget.defaultFilter) {
      widget.onFilterChanged?.call(widget.defaultFilter as F);
    }
    if (widget.defaultSort != null &&
        widget.selectedSort != widget.defaultSort) {
      widget.onSortChanged?.call(widget.defaultSort as S);
    }
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_handleControllerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasNonDefaultFilter =
        widget.defaultFilter != null &&
        widget.selectedFilter != null &&
        widget.selectedFilter != widget.defaultFilter;
    final hasNonDefaultSort =
        widget.defaultSort != null &&
        widget.selectedSort != null &&
        widget.selectedSort != widget.defaultSort;
    final hasActiveCriteria =
        _hasQuery || hasNonDefaultFilter || hasNonDefaultSort;

    final activeFilterItem = hasNonDefaultFilter
        ? widget.filters
              .where((item) => item.value == widget.selectedFilter)
              .firstOrNull
        : null;
    final activeSortOption = hasNonDefaultSort && !widget.isWide
        ? widget.sortOptions
              .where((option) => option.value == widget.selectedSort)
              .firstOrNull
        : null;

    final colorScheme = context.colorScheme;
    final semantic = context.semanticColors;

    final metadataWidgets = <Widget>[
      if (widget.resultsCountText != null)
        Text(
          widget.resultsCountText!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.label(context.textTheme)?.copyWith(
            color: semantic.mutedForeground,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      if (activeFilterItem != null)
        _CriteriaPill(
          label: activeFilterItem.label,
          icon: activeFilterItem.icon,
          accentColor: activeFilterItem.accentColor,
        ),
      if (activeSortOption != null)
        _CriteriaPill(
          label: activeSortOption.shortLabel ?? activeSortOption.label,
          icon: activeSortOption.icon,
        ),
    ];

    final resetButton = widget.resetLabel != null
        ? TextButton.icon(
            onPressed: _handleReset,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              tapTargetSize: MaterialTapTargetSize.padded,
              foregroundColor: colorScheme.primary,
            ),
            icon: const FaIcon(
              FontAwesomeIcons.rotateLeft,
              size: AppIconSize.xs,
            ),
            label: Text(
              widget.resetLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          )
        : IconButton(
            constraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 44,
            ),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: _handleReset,
            icon: FaIcon(
              FontAwesomeIcons.rotateLeft,
              size: AppIconSize.sm,
              color: colorScheme.primary,
            ),
          );

    return AnimatedSize(
      duration: AppDurations.fast,
      curve: Curves.easeOutCubic,
      alignment: AlignmentDirectional.topStart,
      child: AnimatedSwitcher(
        duration: AppDurations.fast,
        child: hasActiveCriteria
            ? Padding(
                key: const ValueKey('activeCriteriaSummary'),
                padding: widget.horizontalPadding.copyWith(top: AppSpacing.xs),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: metadataWidgets.isEmpty
                        ? WrapAlignment.end
                        : WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (metadataWidgets.isNotEmpty)
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: metadataWidgets,
                        ),
                      resetButton,
                    ],
                  ),
                ),
              )
            : const SizedBox.shrink(key: ValueKey('emptyCriteriaSummary')),
      ),
    );
  }
}

class _CriteriaPill extends StatelessWidget {
  const _CriteriaPill({
    required this.label,
    this.icon,
    this.accentColor,
  });

  final String label;
  final FaIconData? icon;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;
    final accent = accentColor;
    final bgColor = accent != null
        ? accent.withValues(alpha: isDark ? 0.22 : 0.12)
        : colorScheme.secondaryContainer;
    final fgColor = accent ?? colorScheme.onSecondaryContainer;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 168),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                FaIcon(icon, size: AppIconSize.xs, color: fgColor),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelSmall?.copyWith(
                    color: fgColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
