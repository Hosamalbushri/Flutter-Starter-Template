import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_merge_compare.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../locator.dart';
import '../bloc/stock_comparison/stock_comparison_cubit.dart';
import '../stock_count_routes.dart';
import '../widgets/quick_count_bottom_sheet.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_search_filter_bar.dart';
import '../widgets/stock_skeletons.dart';
import '../widgets/stock_status_badge.dart';

typedef _ComparisonFilterBarSlice = ({
  String query,
  StockComparisonFilter filter,
  StockComparisonSort sort,
  int totalUniqueItems,
  int conflictCount,
  int exactMatchCount,
  int singleSidedCount,
  int visibleCount,
});

typedef _ComparisonListSlice = ({
  List<StockComparisonRow> filteredRows,
  bool canEditA,
  bool canEditB,
  bool isResolving,
  int totalUniqueItems,
});

class StockComparisonScreen extends StatelessWidget {
  const StockComparisonScreen({
    super.key,
    required this.sessionIdA,
    required this.sessionIdB,
  });

  final String sessionIdA;
  final String sessionIdB;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<StockComparisonCubit>()..load(sessionIdA, sessionIdB),
      child: _StockComparisonView(
        sessionIdA: sessionIdA,
        sessionIdB: sessionIdB,
      ),
    );
  }
}

class _ComparisonScope extends InheritedWidget {
  const _ComparisonScope({
    required this.sessionIdA,
    required this.sessionIdB,
    required super.child,
  });

  final String sessionIdA;
  final String sessionIdB;

  static _ComparisonScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ComparisonScope>()!;

  @override
  bool updateShouldNotify(_ComparisonScope oldWidget) =>
      sessionIdA != oldWidget.sessionIdA || sessionIdB != oldWidget.sessionIdB;
}

class _StockComparisonView extends StatefulWidget {
  const _StockComparisonView({
    required this.sessionIdA,
    required this.sessionIdB,
  });

  final String sessionIdA;
  final String sessionIdB;

  @override
  State<_StockComparisonView> createState() => _StockComparisonViewState();
}

class _StockComparisonViewState extends State<_StockComparisonView> {
  int _lastHandledEffectId = 0;

  Future<void> _openCreateSessionSheet(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<StockComparisonCubit>();
    final state = cubit.state;
    if (state is! StockComparisonLoaded) return;
    final report = state.report;
    final result =
        await showModalBottomSheet<({String title, String warehouse})>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => _ComparisonSessionFormSheet(
            sheetTitle: l10n.stockCountCreateSessionFromComparison,
            confirmLabel: l10n.stockCountCreateSessionFromComparison,
            titleLabel: l10n.stockCountSessionTitle,
            warehouseLabel: l10n.stockCountWarehouse,
            cancelLabel: l10n.commonCancel,
            titleRequiredError: l10n.stockCountSessionTitleRequired,
            warehouseRequiredError: l10n.stockCountWarehouseRequired,
            initialTitle: '${report.sessionA.title} + ${report.sessionB.title}',
            initialWarehouse: report.sessionA.warehouseName,
          ),
        );
    if (result != null && context.mounted) {
      await cubit.createSessionFromComparison(
        title: result.title,
        warehouseName: result.warehouse,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _ComparisonScope(
      sessionIdA: widget.sessionIdA,
      sessionIdB: widget.sessionIdB,
      child: BlocListener<StockComparisonCubit, StockComparisonState>(
        listenWhen: (prev, curr) {
          if (ModalRoute.of(context)?.isCurrent != true) return false;
          if (curr is! StockComparisonLoaded || curr.effect == null) {
            return false;
          }
          return curr.effect!.id != _lastHandledEffectId;
        },
        listener: (context, state) {
          if (state is! StockComparisonLoaded || state.effect == null) return;
          final effect = state.effect!;
          _lastHandledEffectId = effect.id;
          switch (effect) {
            case StockComparisonResolvedEffect():
              AppSnackbar.show(
                context,
                message: l10n.stockCountConflictResolved,
                variant: AppSnackbarVariant.success,
              );
            case StockComparisonSessionCreatedEffect(:final session):
              AppSnackbar.show(
                context,
                message: l10n.stockCountSessionCreatedFromComparison(
                  session.title,
                ),
                variant: AppSnackbarVariant.success,
              );
              context.pushReplacement(StockCountRoutes.session(session.id));
            case StockComparisonErrorEffect(:final message):
              AppSnackbar.show(
                context,
                message: message,
                variant: AppSnackbarVariant.error,
              );
          }
        },
        child:
            BlocSelector<
              StockComparisonCubit,
              StockComparisonState,
              ({bool isLoaded, bool canCreateSession, bool isSaving})
            >(
              selector: (state) => state is StockComparisonLoaded
                  ? (
                      isLoaded: true,
                      canCreateSession: state.report.conflictCount == 0,
                      isSaving: state.isResolving,
                    )
                  : (isLoaded: false, canCreateSession: false, isSaving: false),
              builder: (context, vm) {
                return AppScaffold(
                  title: l10n.stockCountComparisonTitle,
                  padding: EdgeInsets.zero,
                  actions: vm.isLoaded
                      ? [
                          IconButton(
                            icon: const FaIcon(
                              FontAwesomeIcons.print,
                              size: AppIconSize.md,
                            ),
                            tooltip: l10n.stockCountExportPdf,
                            onPressed: () {
                              final state = context
                                  .read<StockComparisonCubit>()
                                  .state;
                              if (state is StockComparisonLoaded) {
                                StockCountExportHelper.openComparisonPreview(
                                  context,
                                  report: state.report,
                                );
                              }
                            },
                          ),
                        ]
                      : null,
                  bottomNavigationBar: vm.canCreateSession
                      ? AppBottomActionBar(
                          child: AppButton(
                            label: l10n.stockCountCreateSessionFromComparison,
                            icon: FontAwesomeIcons.fileCirclePlus,
                            expand: true,
                            isLoading: vm.isSaving,
                            onPressed: vm.isSaving
                                ? null
                                : () => _openCreateSessionSheet(context),
                          ),
                        )
                      : null,
                  body: const _ComparisonPhaseBody(),
                );
              },
            ),
      ),
    );
  }
}

class _ComparisonPhaseBody extends StatelessWidget {
  const _ComparisonPhaseBody();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = _ComparisonScope.of(context);

    return BlocBuilder<StockComparisonCubit, StockComparisonState>(
      buildWhen: (prev, curr) {
        if (prev.runtimeType != curr.runtimeType) return true;
        if (prev is StockComparisonFailure && curr is StockComparisonFailure) {
          return prev.message != curr.message;
        }
        return false;
      },
      builder: (context, state) {
        return switch (state) {
          StockComparisonInitial() => const StockComparisonSkeletonView(),
          StockComparisonLoading(:final progress) =>
            StockComparisonSkeletonView(progress: progress),
          StockComparisonFailure(:final message) => AppErrorView(
            title: l10n.stockCountComparisonTitle,
            message: message,
            retryLabel: l10n.commonRetry,
            onRetry: () => context.read<StockComparisonCubit>().load(
              scope.sessionIdA,
              scope.sessionIdB,
            ),
          ),
          StockComparisonLoaded() => const _ComparisonLoadedBody(),
        };
      },
    );
  }
}

class _ComparisonLoadedBody extends StatefulWidget {
  const _ComparisonLoadedBody();

  @override
  State<_ComparisonLoadedBody> createState() => _ComparisonLoadedBodyState();
}

class _ComparisonLoadedBodyState extends State<_ComparisonLoadedBody> {
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final state = context.read<StockComparisonCubit>().state;
    if (state is StockComparisonLoaded && state.query.isNotEmpty) {
      _searchCtrl.text = state.query;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchCtrl.clear();
    context.read<StockComparisonCubit>().resetFilters();
  }

  Future<void> _openCustomResolve(
    BuildContext context,
    StockComparisonRow row,
  ) async {
    final cubit = context.read<StockComparisonCubit>();
    final state = cubit.state;
    if (state is! StockComparisonLoaded) return;
    final report = state.report;
    final targetItem = !report.sessionB.isCompleted ? row.itemB! : row.itemA!;
    final result = await QuickCountBottomSheet.show(
      context,
      item: targetItem,
      activeUnit: StockCountUnitLevel.main,
    );
    if (result != null && context.mounted) {
      await cubit.resolveConflict(
        row: row,
        choice: ComparisonResolution.customBreakdown,
        customBreakdown: StockQuantityBreakdown(
          main: result.main,
          sub: result.sub,
          analytical: result.analytical,
        ),
        updateSessionA: !report.sessionA.isCompleted,
        updateSessionB: !report.sessionB.isCompleted,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return BlocListener<StockComparisonCubit, StockComparisonState>(
      listenWhen: (prev, curr) {
        if (curr is! StockComparisonLoaded) return false;
        final prevQuery = prev is StockComparisonLoaded ? prev.query : '';
        return prevQuery.isNotEmpty &&
            curr.query.isEmpty &&
            !_searchFocusNode.hasFocus;
      },
      listener: (context, state) {
        if (_searchCtrl.text.isNotEmpty) {
          _searchCtrl.clear();
        }
      },
      child: Column(
        children: [
          BlocSelector<
            StockComparisonCubit,
            StockComparisonState,
            StockComparisonReport?
          >(
            selector: (state) =>
                state is StockComparisonLoaded ? state.report : null,
            builder: (context, report) {
              if (report == null) return const SizedBox.shrink();
              return _ComparisonSummaryHeader(report: report);
            },
          ),
          BlocSelector<
            StockComparisonCubit,
            StockComparisonState,
            _ComparisonFilterBarSlice?
          >(
            selector: (state) {
              if (state is! StockComparisonLoaded) return null;
              return (
                query: state.query,
                filter: state.filter,
                sort: state.sort,
                totalUniqueItems: state.report.totalUniqueItems,
                conflictCount: state.report.conflictCount,
                exactMatchCount: state.report.exactMatchCount,
                singleSidedCount:
                    state.report.onlyInACount + state.report.onlyInBCount,
                visibleCount: state.filteredRows.length,
              );
            },
            builder: (context, vm) {
              if (vm == null) return const SizedBox.shrink();
              return StockSearchFilterBar<
                StockComparisonFilter,
                StockComparisonSort
              >(
                searchController: _searchCtrl,
                searchFocusNode: _searchFocusNode,
                searchHint: l10n.stockCountSearchHint,
                onSearchChanged: (q) =>
                    context.read<StockComparisonCubit>().setQuery(q),
                onSearchClear: () {
                  _searchCtrl.clear();
                  context.read<StockComparisonCubit>().setQuery('');
                },
                filters: [
                  StockFilterChipItem(
                    value: StockComparisonFilter.all,
                    label: l10n.stockCountFilterAll,
                    count: vm.totalUniqueItems,
                  ),
                  StockFilterChipItem(
                    value: StockComparisonFilter.conflicts,
                    label: l10n.stockCountConflictsOnly,
                    count: vm.conflictCount,
                    accentColor: Theme.of(context).colorScheme.error,
                  ),
                  StockFilterChipItem(
                    value: StockComparisonFilter.matched,
                    label: l10n.stockCountFilterMatched,
                    count: vm.exactMatchCount,
                    accentColor: context.semanticColors.success,
                  ),
                  StockFilterChipItem(
                    value: StockComparisonFilter.singleSided,
                    label: l10n.stockCountOnlyInOne,
                    count: vm.singleSidedCount,
                    accentColor: Theme.of(context).colorScheme.tertiary,
                  ),
                ],
                selectedFilter: vm.filter,
                defaultFilter: StockComparisonFilter.all,
                onFilterChanged: (f) =>
                    context.read<StockComparisonCubit>().setFilter(f),
                sortOptions: [
                  StockSortOption(
                    value: StockComparisonSort.conflictsFirst,
                    label: l10n.stockCountSortConflictsFirst,
                    icon: FontAwesomeIcons.triangleExclamation,
                  ),
                  StockSortOption(
                    value: StockComparisonSort.largestDiffDesc,
                    label: l10n.stockCountSortVarianceDesc,
                    icon: FontAwesomeIcons.arrowDownWideShort,
                  ),
                  StockSortOption(
                    value: StockComparisonSort.nameAsc,
                    label: l10n.stockCountSortNameAsc,
                    icon: FontAwesomeIcons.arrowDownAZ,
                  ),
                ],
                selectedSort: vm.sort,
                defaultSort: StockComparisonSort.conflictsFirst,
                onSortChanged: (s) =>
                    context.read<StockComparisonCubit>().setSort(s),
                resultsCountText: l10n.stockCountResultsCount(vm.visibleCount),
                onResetAll: _resetFilters,
              );
            },
          ),
          Expanded(
            child:
                BlocSelector<
                  StockComparisonCubit,
                  StockComparisonState,
                  _ComparisonListSlice?
                >(
                  selector: (state) {
                    if (state is! StockComparisonLoaded) return null;
                    return (
                      filteredRows: state.filteredRows,
                      canEditA: !state.report.sessionA.isCompleted,
                      canEditB: !state.report.sessionB.isCompleted,
                      isResolving: state.isResolving,
                      totalUniqueItems: state.report.totalUniqueItems,
                    );
                  },
                  builder: (context, vm) {
                    if (vm == null) return const SizedBox.shrink();

                    if (vm.filteredRows.isEmpty) {
                      if (vm.totalUniqueItems > 0) {
                        return AppEmptyView(
                          icon: FontAwesomeIcons.magnifyingGlass,
                          title: l10n.stockCountNoMatchingResults,
                          message: l10n.stockCountNoMatchingHint,
                          action: AppButton(
                            label: l10n.stockCountResetFilters,
                            onPressed: _resetFilters,
                          ),
                        );
                      }
                      return AppEmptyView(
                        icon: FontAwesomeIcons.scaleBalanced,
                        title: l10n.stockCountEmptyItems,
                        message: l10n.stockCountComparisonTitle,
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      itemCount: vm.filteredRows.length,
                      itemBuilder: (context, index) {
                        final row = vm.filteredRows[index];
                        return RepaintBoundary(
                          key: ValueKey(
                            '${row.itemA?.id ?? ''}_${row.itemB?.id ?? ''}_${row.sku}',
                          ),
                          child: Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: _ComparisonRowCard(
                              row: row,
                              canEditA: vm.canEditA,
                              canEditB: vm.canEditB,
                              isResolving: vm.isResolving,
                              onAcceptA: () => context
                                  .read<StockComparisonCubit>()
                                  .resolveConflict(
                                    row: row,
                                    choice: ComparisonResolution.acceptA,
                                  ),
                              onAcceptB: () => context
                                  .read<StockComparisonCubit>()
                                  .resolveConflict(
                                    row: row,
                                    choice: ComparisonResolution.acceptB,
                                  ),
                              onCustom: () => _openCustomResolve(context, row),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonSummaryHeader extends StatelessWidget {
  const _ComparisonSummaryHeader({required this.report});

  final StockComparisonReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l10n.stockCountCounterA}: ${report.sessionA.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${l10n.stockCountCounterB}: ${report.sessionB.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _StatBadge(
                label: l10n.stockCountConflictsOnly,
                count: report.conflictCount,
                color: scheme.error,
              ),
              _StatBadge(
                label: l10n.stockCountFilterMatched,
                count: report.exactMatchCount,
                color: context.semanticColors.success,
              ),
              _StatBadge(
                label: l10n.stockCountOnlyInOne,
                count: report.onlyInACount + report.onlyInBCount,
                color: scheme.tertiary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        '$label: $count',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ComparisonRowCard extends StatelessWidget {
  const _ComparisonRowCard({
    required this.row,
    required this.canEditA,
    required this.canEditB,
    required this.isResolving,
    required this.onAcceptA,
    required this.onAcceptB,
    required this.onCustom,
  });

  final StockComparisonRow row;
  final bool canEditA;
  final bool canEditB;
  final bool isResolving;
  final VoidCallback onAcceptA;
  final VoidCallback onAcceptB;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColor = switch (row.status) {
      StockComparisonStatus.matched => context.semanticColors.success,
      StockComparisonStatus.conflict => scheme.error,
      StockComparisonStatus.onlyInA ||
      StockComparisonStatus.onlyInB => scheme.tertiary,
      StockComparisonStatus.bothUncounted => scheme.outline,
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: StockStatusBadge(
                    label: row.diffUnits == 0
                        ? l10n.stockCountMatchedLabel
                        : '${l10n.stockCountDiffLabel}: ${row.diffBreakdown.formatCompact()}',
                    color: statusColor,
                    borderRadius: AppRadius.xs,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            row.sku,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _MetricCol(
                  label: l10n.stockCountExpectedQty,
                  value: row.expectedBreakdown.formatCompact(),
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Expanded(
                child: _MetricCol(
                  label: l10n.stockCountCounterA,
                  value: row.itemA?.isCounted == true
                      ? row.itemA!.countedBreakdown.formatCompact()
                      : '-',
                  color: scheme.primary,
                ),
              ),
              Expanded(
                child: _MetricCol(
                  label: l10n.stockCountCounterB,
                  value: row.itemB?.isCounted == true
                      ? row.itemB!.countedBreakdown.formatCompact()
                      : '-',
                  color: scheme.secondary,
                ),
              ),
            ],
          ),
          if (row.status == StockComparisonStatus.conflict &&
              (canEditA || canEditB)) ...[
            const SizedBox(height: AppSpacing.sm),
            AnimatedOpacity(
              opacity: isResolving ? 0.6 : 1.0,
              duration: AppDurations.fast,
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (canEditB)
                    ActionChip(
                      label: Text(l10n.stockCountResolveAcceptA),
                      onPressed: isResolving ? null : onAcceptA,
                    ),
                  if (canEditA)
                    ActionChip(
                      label: Text(l10n.stockCountResolveAcceptB),
                      onPressed: isResolving ? null : onAcceptB,
                    ),
                  ActionChip(
                    label: Text(l10n.stockCountResolveCustom),
                    onPressed: isResolving ? null : onCustom,
                  ),
                  if (isResolving)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(start: AppSpacing.xs),
                      child: AppLoading(size: AppIconSize.sm),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  const _MetricCol({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ComparisonSessionFormSheet extends StatefulWidget {
  const _ComparisonSessionFormSheet({
    required this.sheetTitle,
    required this.confirmLabel,
    required this.titleLabel,
    required this.warehouseLabel,
    required this.cancelLabel,
    required this.titleRequiredError,
    required this.warehouseRequiredError,
    required this.initialTitle,
    required this.initialWarehouse,
  });

  final String sheetTitle;
  final String confirmLabel;
  final String titleLabel;
  final String warehouseLabel;
  final String cancelLabel;
  final String titleRequiredError;
  final String warehouseRequiredError;
  final String initialTitle;
  final String initialWarehouse;

  @override
  State<_ComparisonSessionFormSheet> createState() =>
      _ComparisonSessionFormSheetState();
}

class _ComparisonSessionFormSheetState
    extends State<_ComparisonSessionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _warehouseCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _warehouseCtrl = TextEditingController(text: widget.initialWarehouse);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _warehouseCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.of(context).pop((
      title: _titleCtrl.text.trim(),
      warehouse: _warehouseCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.sheetTitle, style: context.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _titleCtrl,
              label: widget.titleLabel,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? widget.titleRequiredError
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _warehouseCtrl,
              label: widget.warehouseLabel,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? widget.warehouseRequiredError
                  : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: widget.cancelLabel,
                    variant: AppButtonVariant.outlined,
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: widget.confirmLabel,
                    expand: true,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
