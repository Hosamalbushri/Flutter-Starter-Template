import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_merge_compare.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../locator.dart';
import '../bloc/stock_comparison/stock_comparison_cubit.dart';
import '../widgets/quick_count_bottom_sheet.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_status_badge.dart';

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

  Future<void> _openCustomResolve(
    BuildContext context,
    StockComparisonReport report,
    StockComparisonRow row,
  ) async {
    final targetItem = !report.sessionB.isCompleted
        ? row.itemB!
        : row.itemA!;
    final result = await QuickCountBottomSheet.show(
      context,
      item: targetItem,
      activeUnit: StockCountUnitLevel.main,
    );
    if (result != null && context.mounted) {
      await context.read<StockComparisonCubit>().resolveConflict(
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
    return BlocConsumer<StockComparisonCubit, StockComparisonState>(
      listenWhen: (prev, curr) {
        if (ModalRoute.of(context)?.isCurrent != true) return false;
        if (curr is! StockComparisonLoaded || curr.effect == null) return false;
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
          case StockComparisonErrorEffect(:final message):
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
        }
      },
      builder: (context, state) {
        return switch (state) {
          StockComparisonInitial() || StockComparisonLoading() => AppScaffold(
            title: l10n.stockCountComparisonTitle,
            padding: EdgeInsets.zero,
            body: const AppSkeletonList(hasLeading: false),
          ),
          StockComparisonFailure(:final message) => AppScaffold(
            title: l10n.stockCountComparisonTitle,
            padding: EdgeInsets.zero,
            body: AppErrorView(
              title: l10n.stockCountComparisonTitle,
              message: message,
              retryLabel: l10n.commonRetry,
              onRetry: () => context.read<StockComparisonCubit>().load(
                widget.sessionIdA,
                widget.sessionIdB,
              ),
            ),
          ),
          StockComparisonLoaded(
            :final report,
            :final filter,
            :final filteredRows,
            :final isResolving,
          ) =>
            AppScaffold(
              title: l10n.stockCountComparisonTitle,
              padding: EdgeInsets.zero,
              actions: [
                IconButton(
                  icon: const Icon(Icons.print_outlined),
                  tooltip: l10n.stockCountExportPdf,
                  onPressed: () => StockCountExportHelper.openComparisonPreview(
                    context,
                    report: report,
                  ),
                ),
              ],
              body: Column(
                children: [
                  _ComparisonSummaryHeader(report: report),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        AppSearchField(
                          hint: l10n.stockCountSearchHint,
                          onChanged: (q) =>
                              context.read<StockComparisonCubit>().setQuery(q),
                          onClear: () =>
                              context.read<StockComparisonCubit>().setQuery(''),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterChip(
                                label:
                                    '${l10n.stockCountFilterAll} (${report.totalUniqueItems})',
                                selected: filter == StockComparisonFilter.all,
                                onTap: () => context
                                    .read<StockComparisonCubit>()
                                    .setFilter(StockComparisonFilter.all),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              _FilterChip(
                                label:
                                    '${l10n.stockCountConflictsOnly} (${report.conflictCount})',
                                selected:
                                    filter == StockComparisonFilter.conflicts,
                                onTap: () => context
                                    .read<StockComparisonCubit>()
                                    .setFilter(StockComparisonFilter.conflicts),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              _FilterChip(
                                label:
                                    '${l10n.stockCountFilterMatched} (${report.exactMatchCount})',
                                selected:
                                    filter == StockComparisonFilter.matched,
                                onTap: () => context
                                    .read<StockComparisonCubit>()
                                    .setFilter(StockComparisonFilter.matched),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              _FilterChip(
                                label:
                                    '${l10n.stockCountOnlyInOne} (${report.onlyInACount + report.onlyInBCount})',
                                selected:
                                    filter == StockComparisonFilter.singleSided,
                                onTap: () => context
                                    .read<StockComparisonCubit>()
                                    .setFilter(
                                      StockComparisonFilter.singleSided,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filteredRows.isEmpty
                        ? AppEmptyView(
                            icon: FontAwesomeIcons.scaleBalanced,
                            title: l10n.stockCountEmptyItems,
                            message: l10n.stockCountComparisonTitle,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              AppSpacing.xs,
                              AppSpacing.lg,
                              AppSpacing.xl,
                            ),
                            itemCount: filteredRows.length,
                            itemBuilder: (context, index) {
                              final row = filteredRows[index];
                              return RepaintBoundary(
                                key: ValueKey('${row.sku}_${row.barcode}'),
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: _ComparisonRowCard(
                                    row: row,
                                    canEditA: !report.sessionA.isCompleted,
                                    canEditB: !report.sessionB.isCompleted,
                                    isResolving: isResolving,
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
                                    onCustom: () => _openCustomResolve(
                                      context,
                                      report,
                                      row,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
        };
      },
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
          Row(
            children: [
              _StatBadge(
                label: l10n.stockCountConflictsOnly,
                count: report.conflictCount,
                color: scheme.error,
              ),
              const SizedBox(width: AppSpacing.sm),
              _StatBadge(
                label: l10n.stockCountFilterMatched,
                count: report.exactMatchCount,
                color: context.semanticColors.success,
              ),
              const SizedBox(width: AppSpacing.sm),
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
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        '$label: $count',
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
              StockStatusBadge(
                label: row.diffUnits == 0
                    ? l10n.stockCountMatchedLabel
                    : '${l10n.stockCountDiffLabel}: ${row.diffBreakdown.formatCompact()}',
                color: statusColor,
                borderRadius: AppRadius.xs,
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
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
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
              ],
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
    );
  }
}
