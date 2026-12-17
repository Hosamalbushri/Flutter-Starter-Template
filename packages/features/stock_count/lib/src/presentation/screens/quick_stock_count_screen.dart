import 'package:app_ui/app_ui.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_count_settings.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import '../widgets/quick_count_bottom_sheet.dart';
import '../widgets/quick_count_grid_tile.dart';
import '../widgets/quick_count_spotlight_card.dart';
import '../widgets/stock_bottom_dock.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_count_scan_actions.dart';
import '../widgets/stock_search_filter_bar.dart';
import '../widgets/stock_unit_tier_selector.dart';

typedef _QuickFilterBarSlice = ({
  String searchQuery,
  StockCountFilter filter,
  StockItemsSort sort,
  int totalItems,
  int countedItems,
  int surplusItems,
  int shortageItems,
  int discrepancyItems,
  int totalMatching,
  bool isCompleted,
  int positiveExpectedItems,
  int zeroExpectedItems,
  int negativeExpectedItems,
});

typedef _QuickSpotlightSlice = ({
  StockCountItem? spotlightItem,
  StockCountUnitLevel activeUnit,
  bool isCompleted,
});

typedef _QuickGridSlice = ({
  List<StockCountItem> items,
  bool isLoadingMore,
  String? lastScannedItemId,
  StockCountUnitLevel activeUnit,
  bool isCompleted,
  int totalItems,
});

typedef _QuickSidePanelSlice = ({
  StockCountSession session,
  StockCountItem? spotlightItem,
  StockCountUnitLevel activeUnit,
  bool isFinalizing,
});

typedef _QuickBottomBarSlice = ({
  StockCountSession session,
  bool isFinalizing,
});

/// POS-inspired high-speed stock counting screen:
/// - Mobile: Thumb-zone sticky bottom bar + spotlight card + paginated 2-col grid.
/// - Tablet/Wide (>=720dp): 65/35 split-screen catalog grid + live spotlight panel.
class QuickStockCountScreen extends StatefulWidget {
  const QuickStockCountScreen({super.key});

  @override
  State<QuickStockCountScreen> createState() => _QuickStockCountScreenState();
}

class _QuickStockCountScreenState extends State<QuickStockCountScreen> {
  int _lastHandledEffectId = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocListener<StockCountDetailBloc, StockCountDetailState>(
      listenWhen: (prev, curr) {
        if (ModalRoute.of(context)?.isCurrent != true) return false;
        if (curr is! StockCountDetailLoaded || curr.effect == null) return false;
        return curr.effect!.id != _lastHandledEffectId;
      },
      listener: (context, state) {
        if (state is! StockCountDetailLoaded || state.effect == null) return;
        final effect = state.effect!;
        _lastHandledEffectId = effect.id;

        switch (effect) {
          case StockCountFinalizedEffect():
            Navigator.of(context).pop();
          case StockCountUnknownBarcodeEffect(:final barcode):
            if (StockCountSettings.current.unknownBarcodeBehavior !=
                StockUnknownBarcodeBehavior.ignoreSilent) {
              AppSnackbar.show(
                context,
                message: l10n.stockCountBarcodeUnknown(barcode),
                variant: AppSnackbarVariant.warning,
              );
            }
            context.read<StockCountDetailBloc>().add(
              const StockCountUnknownBarcodeDismissed(),
            );
          case StockCountOpenItemDetailsEffect(:final item):
            final st = context.read<StockCountDetailBloc>().state;
            final unit = st is StockCountDetailLoaded
                ? st.activeUnit
                : StockCountUnitLevel.main;
            final bloc = context.read<StockCountDetailBloc>();
            QuickCountBottomSheet.show(
              context,
              item: item,
              activeUnit: unit,
            ).then((result) {
              if (result != null && context.mounted) {
                bloc.add(
                  StockCountItemQtyUpdated(
                    itemId: item.id,
                    mainQty: result.main,
                    subQty: result.sub,
                    analyticalQty: result.analytical,
                    notes: result.notes,
                  ),
                );
              }
            });
          case StockCountBatchAppliedEffect(:final count):
            AppSnackbar.show(
              context,
              message: l10n.stockCountBatchApplied(count),
              variant: AppSnackbarVariant.success,
            );
          case StockCountBarcodeLinkedEffect(:final itemName):
            AppSnackbar.show(
              context,
              message: l10n.stockCountBarcodeLinked(itemName),
              variant: AppSnackbarVariant.success,
            );
          case StockCountUndoAvailableEffect(:final itemName):
            AppSnackbar.show(
              context,
              message: l10n.stockCountUndoMatch(itemName),
              duration: const Duration(seconds: 5),
              actionLabel: l10n.commonUndo,
              onAction: () => context.read<StockCountDetailBloc>().add(
                const StockCountLastActionUndone(),
              ),
            );
          case StockCountExportReadyEffect(
            :final session,
            :final items,
            :final filter,
          ):
            StockCountExportHelper.openPreview(
              context,
              session: session,
              items: items,
              filter: filter,
            );
          case StockCountDetailErrorEffect(:final message):
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
        }
      },
      child: AppHardwareBarcodeListener(
        onBarcodeScanned: (code) =>
            StockCountScanActions.dispatchScannedCode(context, code),
        child: BlocSelector<
          StockCountDetailBloc,
          StockCountDetailState,
          ({bool isLoaded, bool inlineScannerOpen, bool isCompleted})
        >(
        selector: (state) => state is StockCountDetailLoaded
            ? (
                isLoaded: true,
                inlineScannerOpen: state.inlineScannerOpen,
                isCompleted: state.session.isCompleted,
              )
            : (
                isLoaded: false,
                inlineScannerOpen: false,
                isCompleted: false,
              ),
        builder: (context, vm) {
          return AppScaffold(
            title: l10n.stockCountQuickMode,
            padding: EdgeInsets.zero,
            actions: vm.isLoaded
                ? [
                    IconButton(
                      icon: FaIcon(
                        vm.inlineScannerOpen
                            ? FontAwesomeIcons.videoSlash
                            : FontAwesomeIcons.barcode,
                        size: AppIconSize.md,
                      ),
                      tooltip: l10n.stockCountInlineScanner,
                      onPressed: vm.isCompleted
                          ? null
                          : () => context.read<StockCountDetailBloc>().add(
                              const StockCountInlineScannerToggled(),
                            ),
                    ),
                  ]
                : null,
            body: const _QuickCountPhaseBody(),
          );
        },
      ),
      ),
    );
  }
}

class _QuickCountPhaseBody extends StatelessWidget {
  const _QuickCountPhaseBody();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StockCountDetailBloc, StockCountDetailState>(
      buildWhen: (prev, curr) =>
          (prev is StockCountDetailLoaded) != (curr is StockCountDetailLoaded),
      builder: (context, state) {
        if (state is! StockCountDetailLoaded) {
          return const AppSkeletonList(hasLeading: false);
        }
        return const _QuickCountLoadedBody();
      },
    );
  }
}

class _QuickCountLoadedBody extends StatefulWidget {
  const _QuickCountLoadedBody();

  @override
  State<_QuickCountLoadedBody> createState() => _QuickCountLoadedBodyState();
}

class _QuickCountLoadedBodyState extends State<_QuickCountLoadedBody> {
  final _scrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _collapseSearchNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    final state = context.read<StockCountDetailBloc>().state;
    if (state is StockCountDetailLoaded && state.searchQuery.isNotEmpty) {
      _searchCtrl.text = state.searchQuery;
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _collapseSearchNotifier.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final state = context.read<StockCountDetailBloc>().state;
    if (state is! StockCountDetailLoaded ||
        !state.hasMore ||
        state.isLoadingMore) {
      return;
    }
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    if (maxScroll > 0 && _scrollCtrl.position.pixels >= maxScroll * 0.8) {
      context.read<StockCountDetailBloc>().add(
        const StockCountNextPageRequested(),
      );
    }
  }

  void _resetFilters() {
    _searchCtrl.clear();
    context.read<StockCountDetailBloc>().add(const StockCountFiltersReset());
  }

  void _adjustItem(
    BuildContext context,
    StockCountItem item,
    StockCountUnitLevel unit,
    int delta,
  ) {
    _collapseSearchNotifier.value++;
    final next = item.countedBreakdown.addToLevel(
      delta,
      unit,
      subFactor: item.subUnitFactor,
      analyticalFactor: item.analyticalUnitFactor,
    );
    context.read<StockCountDetailBloc>().add(
      StockCountItemQtyUpdated(
        itemId: item.id,
        mainQty: next.main,
        subQty: next.sub,
        analyticalQty: next.analytical,
      ),
    );
  }

  Future<void> _openQuickEdit(
    BuildContext context,
    StockCountItem item,
    StockCountUnitLevel activeUnit,
  ) async {
    final result = await QuickCountBottomSheet.show(
      context,
      item: item,
      activeUnit: activeUnit,
    );
    if (result != null && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        StockCountItemQtyUpdated(
          itemId: item.id,
          mainQty: result.main,
          subQty: result.sub,
          analyticalQty: result.analytical,
          notes: result.notes,
        ),
      );
    }
  }

  Future<void> _confirmFinalize(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await AppConfirmDialog.show(
      context,
      title: l10n.stockCountFinalize,
      message: l10n.stockCountFinalizeConfirm,
      confirmLabel: l10n.stockCountFinalize,
      cancelLabel: l10n.commonCancel,
    );
    if (ok && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        const StockCountSessionFinalized(),
      );
    }
  }

  StockCountItem? _resolveSpotlight(StockCountDetailLoaded state) {
    return state.spotlightItem ??
        (state.lastScannedItemId != null
            ? state.items
                  .where((i) => i.id == state.lastScannedItemId)
                  .firstOrNull
            : null);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<StockCountDetailBloc, StockCountDetailState>(
      listenWhen: (prev, curr) {
        if (curr is! StockCountDetailLoaded) return false;
        final prevQuery = prev is StockCountDetailLoaded
            ? prev.searchQuery
            : '';
        return prevQuery.isNotEmpty &&
            curr.searchQuery.isEmpty &&
            !_searchFocusNode.hasFocus;
      },
      listener: (context, state) {
        if (_searchCtrl.text.isNotEmpty) {
          _searchCtrl.clear();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;
          if (isWide) {
            return Row(
              children: [
                Expanded(
                  flex: 65,
                  child: _buildCatalogColumn(
                    context,
                    crossAxisCount: constraints.maxWidth >= 1024 ? 3 : 2,
                    showMobileSpotlight: false,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  color: Theme.of(
                    context,
                  ).colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
                Expanded(
                  flex: 35,
                  child: _buildWideSidePanel(context),
                ),
              ],
            );
          }

          return Column(
            children: [
              Expanded(
                child: _buildCatalogColumn(
                  context,
                  crossAxisCount: 2,
                  showMobileSpotlight: true,
                ),
              ),
              _buildBottomActionBar(context),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCatalogColumn(
    BuildContext context, {
    required int crossAxisCount,
    required bool showMobileSpotlight,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final tileExtent = 108.0 + (textScale * 40.0).clamp(40.0, 84.0);

    return CustomScrollView(
      controller: _scrollCtrl,
      slivers: [
        SliverToBoxAdapter(
          child: BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            ({bool inlineScannerOpen, bool isCompleted})
          >(
            selector: (state) => state is StockCountDetailLoaded
                ? (
                    inlineScannerOpen: state.inlineScannerOpen,
                    isCompleted: state.session.isCompleted,
                  )
                : (inlineScannerOpen: false, isCompleted: true),
            builder: (context, vm) {
              return AnimatedSize(
                duration: AppDurations.fast,
                child: vm.inlineScannerOpen && !vm.isCompleted
                    ? SizedBox(
                        height: 170,
                        child: AppBarcodeScannerView(
                          config: const BarcodeScanConfig(
                            autoCloseOnDetect: false,
                            enableZoom: false,
                            allowGalleryPick: false,
                          ),
                          onDetect: (result) {
                            HapticFeedback.mediumImpact();
                            context.read<StockCountDetailBloc>().add(
                              StockCountBarcodeScanned(result.rawValue),
                            );
                          },
                        ),
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            _QuickFilterBarSlice?
          >(
            selector: (state) {
              if (state is! StockCountDetailLoaded) return null;
              return (
                searchQuery: state.searchQuery,
                filter: state.filter,
                sort: state.sort,
                totalItems: state.session.totalItems,
                countedItems: state.session.countedItems,
                surplusItems: state.session.surplusItems,
                shortageItems: state.session.shortageItems,
                discrepancyItems: state.session.discrepancyItems,
                totalMatching: state.totalMatching,
                isCompleted: state.session.isCompleted,
                positiveExpectedItems: state.session.positiveExpectedItems,
                zeroExpectedItems: state.session.zeroExpectedItems,
                negativeExpectedItems: state.session.negativeExpectedItems,
              );
            },
            builder: (context, vm) {
              if (vm == null) return const SizedBox.shrink();
              final detailBloc = context.read<StockCountDetailBloc>();
              return StockSearchFilterBar<StockCountFilter, StockItemsSort>(
                searchController: _searchCtrl,
                searchFocusNode: _searchFocusNode,
                searchHint: l10n.stockCountSearchHint,
                collapsibleSearch: true,
                collapseSearchListenable: _collapseSearchNotifier,
                searchScope: detailBloc.searchScope,
                onSearchScopeChanged: (scope) {
                  setState(() {});
                  detailBloc.add(StockCountSearchScopeChanged(scope));
                },
                onSearchChanged: (v) =>
                    detailBloc.add(StockCountSearchChanged(v)),
                onSearchClear: () {
                  _searchCtrl.clear();
                  context.read<StockCountDetailBloc>().add(
                    const StockCountSearchChanged(''),
                  );
                },
                trailingAction: IconButton.filled(
                  onPressed: vm.isCompleted
                      ? null
                      : () => StockCountScanActions.openSingleScan(context),
                  tooltip: l10n.stockCountScanSingle,
                  style: IconButton.styleFrom(
                    fixedSize: const Size(44, 36),
                    padding: EdgeInsets.zero,
                    shape: const StadiumBorder(),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  icon: const FaIcon(
                    FontAwesomeIcons.barcode,
                    size: AppIconSize.sm,
                  ),
                ),
                filters: [
                  StockFilterChipItem(
                    value: StockCountFilter.all,
                    label: l10n.stockCountFilterAll,
                    count: vm.positiveExpectedItems,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.uncounted,
                    label: l10n.stockCountFilterUncounted,
                    count: (vm.totalItems - vm.countedItems).clamp(
                      0,
                      vm.totalItems,
                    ),
                    accentColor: scheme.outline,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.surplus,
                    label: l10n.inventoryStatusOverage,
                    count: vm.surplusItems,
                    accentColor: scheme.primary,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.shortage,
                    label: l10n.inventoryStatusShortage,
                    count: vm.shortageItems,
                    accentColor: scheme.error,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.zeroExpected,
                    label: Directionality.of(context) == TextDirection.rtl
                        ? 'صفري'
                        : 'Zero',
                    count: vm.zeroExpectedItems,
                    accentColor: scheme.secondary,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.negativeExpected,
                    label: Directionality.of(context) == TextDirection.rtl
                        ? 'سالب'
                        : 'Negative',
                    count: vm.negativeExpectedItems,
                    accentColor: scheme.error,
                  ),
                ],
                selectedFilter: vm.filter,
                defaultFilter: StockCountFilter.all,
                onFilterChanged: (f) => context
                    .read<StockCountDetailBloc>()
                    .add(StockCountFilterChanged(f)),
                sortOptions: [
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
                ],
                selectedSort: vm.sort,
                defaultSort: StockItemsSort.nameAsc,
                onSortChanged: (s) => context.read<StockCountDetailBloc>().add(
                  StockCountSortChanged(s),
                ),
                resultsCountText: l10n.stockCountResultsCount(vm.totalMatching),
                onResetAll: _resetFilters,
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child:
              BlocSelector<StockCountDetailBloc, StockCountDetailState, bool>(
                selector: (s) => s is StockCountDetailLoaded && s.isQuerying,
                builder: (context, isQuerying) {
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: isQuerying
                        ? const LinearProgressIndicator(minHeight: 2.5)
                        : const SizedBox(height: 2.5),
                  );
                },
              ),
        ),
        SliverToBoxAdapter(
          child:
              BlocSelector<StockCountDetailBloc, StockCountDetailState, bool>(
                selector: (s) =>
                    s is StockCountDetailLoaded && s.isProcessingAction,
                builder: (context, isProcessing) {
                  final isRtl = Directionality.of(context) == TextDirection.rtl;
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: isProcessing
                        ? Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.full,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const AppLoading(size: AppIconSize.xs),
                                    const SizedBox(width: AppSpacing.xs),
                                    Text(
                                      isRtl
                                          ? 'جاري إيجاد الصنف...'
                                          : 'Locating item...',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  );
                },
              ),
        ),
        SliverToBoxAdapter(
          child: BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            ({StockCountUnitLevel activeUnit, bool isCompleted})
          >(
            selector: (state) => state is StockCountDetailLoaded
                ? (
                    activeUnit: state.activeUnit,
                    isCompleted: state.session.isCompleted,
                  )
                : (
                    activeUnit: StockCountUnitLevel.main,
                    isCompleted: true,
                  ),
            builder: (context, vm) {
              if (vm.isCompleted) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StockUnitTierSelector(
                      activeUnit: vm.activeUnit,
                      onChanged: (unit) =>
                          context.read<StockCountDetailBloc>().add(
                            StockCountActiveUnitChanged(unit),
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.stockCountTapToCountHint,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (showMobileSpotlight)
          SliverToBoxAdapter(
            child: BlocSelector<
              StockCountDetailBloc,
              StockCountDetailState,
              _QuickSpotlightSlice?
            >(
              selector: (state) {
                if (state is! StockCountDetailLoaded) return null;
                return (
                  spotlightItem: _resolveSpotlight(state),
                  activeUnit: state.activeUnit,
                  isCompleted: state.session.isCompleted,
                );
              },
              builder: (context, vm) {
                if (vm == null || vm.spotlightItem == null) {
                  return const SizedBox.shrink();
                }
                final spotlightItem = vm.spotlightItem!;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.xs,
                  ),
                  child: QuickCountSpotlightCard(
                    item: spotlightItem,
                    activeUnit: vm.activeUnit,
                    onAdjust: vm.isCompleted
                        ? (_) {}
                        : (delta) => _adjustItem(
                            context,
                            spotlightItem,
                            vm.activeUnit,
                            delta,
                          ),
                    onMatchExpected:
                        (vm.isCompleted ||
                            spotlightItem.expectedBreakdown.main < 0 ||
                            spotlightItem.expectedBreakdown.sub < 0 ||
                            spotlightItem.expectedBreakdown.analytical < 0)
                        ? () {}
                        : () => context.read<StockCountDetailBloc>().add(
                            StockCountItemMatchedExpected(spotlightItem.id),
                          ),
                    onEdit: vm.isCompleted
                        ? () {}
                        : () => _openQuickEdit(
                            context,
                            spotlightItem,
                            vm.activeUnit,
                          ),
                  ),
                );
              },
            ),
          ),
        BlocSelector<
          StockCountDetailBloc,
          StockCountDetailState,
          _QuickGridSlice?
        >(
          selector: (state) {
            if (state is! StockCountDetailLoaded) return null;
            return (
              items: state.items,
              isLoadingMore: state.isLoadingMore,
              lastScannedItemId: state.lastScannedItemId,
              activeUnit: state.activeUnit,
              isCompleted: state.session.isCompleted,
              totalItems: state.session.totalItems,
            );
          },
          builder: (context, vm) {
            if (vm == null) {
              return const SliverToBoxAdapter(child: SizedBox.shrink());
            }

            if (vm.items.isEmpty) {
              if (vm.totalItems > 0) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppEmptyView(
                    icon: FontAwesomeIcons.magnifyingGlass,
                    title: l10n.stockCountNoMatchingResults,
                    message: l10n.stockCountNoMatchingHint,
                    action: AppButton(
                      label: l10n.stockCountResetFilters,
                      onPressed: _resetFilters,
                    ),
                  ),
                );
              }
              return SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyView(
                  icon: FontAwesomeIcons.boxOpen,
                  title: l10n.stockCountEmptyItems,
                  message: l10n.stockCountTapToCountHint,
                ),
              );
            }

            return SliverMainAxisGroup(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    vm.isLoadingMore ? AppSpacing.sm : AppSpacing.lg,
                  ),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      mainAxisExtent: tileExtent,
                    ),
                    itemCount: vm.items.length,
                    itemBuilder: (context, index) {
                      final item = vm.items[index];
                      return QuickCountGridTile(
                        key: ValueKey(item.id),
                        item: item,
                        isHighlighted: item.id == vm.lastScannedItemId,
                        onTapIncrement: vm.isCompleted
                            ? () {}
                            : () => _adjustItem(context, item, vm.activeUnit, 1),
                        onEdit: vm.isCompleted
                            ? () {}
                            : () {
                                _collapseSearchNotifier.value++;
                                _openQuickEdit(context, item, vm.activeUnit);
                              },
                      );
                    },
                  ),
                ),
                if (vm.isLoadingMore)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.lg),
                      child: Center(child: AppLoading()),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildWideSidePanel(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return BlocSelector<
      StockCountDetailBloc,
      StockCountDetailState,
      _QuickSidePanelSlice?
    >(
      selector: (state) {
        if (state is! StockCountDetailLoaded) return null;
        return (
          session: state.session,
          spotlightItem: _resolveSpotlight(state),
          activeUnit: state.activeUnit,
          isFinalizing: state.isFinalizing,
        );
      },
      builder: (context, vm) {
        if (vm == null) return const SizedBox.shrink();
        final session = vm.session;
        final total = session.totalItems;
        final counted = session.countedItems;
        final pct = total == 0 ? 0 : ((counted / total) * 100).round();
        final spotlightItem = vm.spotlightItem;

        return ColoredBox(
          color: scheme.surfaceContainerLowest,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l10n.stockCountProgressLabel}: $pct% ($counted/$total)',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                              child: LinearProgressIndicator(
                                value: total == 0
                                    ? 0
                                    : (counted / total).clamp(0.0, 1.0),
                                minHeight: 6,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  Text(
                                    '${l10n.stockCountMatchedLabel}: ${session.matchedItems}',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: context.semanticColors.success,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                  Text(
                                    '${l10n.stockCountDiscrepancyLabel}: ${session.discrepancyItems}',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: scheme.error,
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
                      if (spotlightItem != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        QuickCountSpotlightCard(
                          item: spotlightItem,
                          activeUnit: vm.activeUnit,
                          onAdjust: session.isCompleted
                              ? (_) {}
                              : (delta) => _adjustItem(
                                  context,
                                  spotlightItem,
                                  vm.activeUnit,
                                  delta,
                                ),
                          onMatchExpected:
                              (session.isCompleted ||
                                  spotlightItem.expectedBreakdown.main < 0 ||
                                  spotlightItem.expectedBreakdown.sub < 0 ||
                                  spotlightItem.expectedBreakdown.analytical <
                                      0)
                              ? () {}
                              : () => context.read<StockCountDetailBloc>().add(
                                  StockCountItemMatchedExpected(
                                    spotlightItem.id,
                                  ),
                                ),
                          onEdit: session.isCompleted
                              ? () {}
                              : () => _openQuickEdit(
                                  context,
                                  spotlightItem,
                                  vm.activeUnit,
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (session.isCompleted)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Text(
                            l10n.stockCountSessionLockedHint,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else ...[
                        AppButton(
                          label: l10n.stockCountScanBatch,
                          icon: FontAwesomeIcons.qrcode,
                          size: AppButtonSize.large,
                          expand: true,
                          onPressed: vm.isFinalizing
                              ? null
                              : () => StockCountScanActions.openBatchScan(
                                  context,
                                ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: l10n.stockCountFinalize,
                          icon: FontAwesomeIcons.circleCheck,
                          variant: AppButtonVariant.tonal,
                          size: AppButtonSize.large,
                          expand: true,
                          isLoading: vm.isFinalizing,
                          onPressed: () => _confirmFinalize(context),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomActionBar(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;

    return BlocSelector<
      StockCountDetailBloc,
      StockCountDetailState,
      _QuickBottomBarSlice?
    >(
      selector: (state) {
        if (state is! StockCountDetailLoaded) return null;
        return (session: state.session, isFinalizing: state.isFinalizing);
      },
      builder: (context, vm) {
        if (vm == null) return const SizedBox.shrink();
        final session = vm.session;
        final total = session.totalItems;
        final counted = session.countedItems;
        final pct = total == 0 ? 0 : ((counted / total) * 100).round();

        final summaryColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$pct% · $counted/$total',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              '${l10n.stockCountDiscrepancyLabel}: ${session.discrepancyItems}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: session.discrepancyItems > 0
                    ? scheme.error
                    : context.semanticColors.success,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        );

        if (session.isCompleted) {
          return StockBottomDock(
            child: Row(
              children: [
                Flexible(child: summaryColumn),
                const SizedBox(width: AppSpacing.md),
                Flexible(
                  child: Text(
                    l10n.stockCountSessionLockedHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return StockBottomDock(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact =
                  constraints.maxWidth < 340 || textScale > 1.2;

              final batchButton = AppButton(
                label: l10n.stockCountScanBatch,
                icon: FontAwesomeIcons.qrcode,
                size: isCompact ? AppButtonSize.small : AppButtonSize.medium,
                expand: true,
                onPressed: vm.isFinalizing
                    ? null
                    : () => StockCountScanActions.openBatchScan(context),
              );

              final finalizeButton = SizedBox(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
                child: IconButton.filledTonal(
                  tooltip: l10n.stockCountFinalize,
                  onPressed: vm.isFinalizing
                      ? null
                      : () => _confirmFinalize(context),
                  icon: vm.isFinalizing
                      ? const AppLoading(size: AppIconSize.md)
                      : const FaIcon(
                          FontAwesomeIcons.circleCheck,
                          size: AppIconSize.md,
                        ),
                ),
              );

              if (isCompact) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    summaryColumn,
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(child: batchButton),
                        const SizedBox(width: AppSpacing.xs),
                        finalizeButton,
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Flexible(child: summaryColumn),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(flex: 2, child: batchButton),
                  const SizedBox(width: AppSpacing.xs),
                  finalizeButton,
                ],
              );
            },
          ),
        );
      },
    );
  }
}
