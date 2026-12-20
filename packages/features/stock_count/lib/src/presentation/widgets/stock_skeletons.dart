import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_merge_compare.dart';

/// Compact progress banner shown during large session merge or comparison
/// operations so the user immediately sees phase and item progress.
class StockOperationProgressBanner extends StatelessWidget {
  const StockOperationProgressBanner({
    super.key,
    required this.progress,
    required this.isMerge,
  });

  final StockOperationProgress? progress;
  final bool isMerge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final p = progress;
    final label = switch (p?.phase) {
      StockOperationPhase.reading => l10n.stockCountOperationReading,
      StockOperationPhase.processing =>
        isMerge
            ? l10n.stockCountOperationMerging
            : l10n.stockCountOperationComparing,
      StockOperationPhase.saving => l10n.stockCountOperationSaving,
      null =>
        isMerge
            ? l10n.stockCountOperationMerging
            : l10n.stockCountOperationComparing,
    };
    final fraction = p?.fraction;
    final countText = (p != null && p.total > 0)
        ? l10n.stockCountOperationItemsProgress(p.processed, p.total)
        : null;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppLoading(size: AppIconSize.sm),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (countText != null)
                Text(
                  countText,
                  style: context.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared collapsed filter-bar skeleton (tabs + divider + search + sort)
/// matching `StockSearchFilterBar`.
class _StockFilterBarSkeleton extends StatelessWidget {
  const _StockFilterBarSkeleton({
    required this.tabCount,
    required this.tabWidths,
  });

  final int tabCount;
  final List<double> tabWidths;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: AppSkeletonTabs(
              tabCount: tabCount,
              tabWidths: tabWidths,
              height: 34,
              padding: EdgeInsets.zero,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: SizedBox(
              height: 22,
              child: VerticalDivider(
                width: 1,
                thickness: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
          ),
          const AppSkeleton.circle(size: 36),
          const SizedBox(width: AppSpacing.xs),
          const AppSkeleton.circle(size: 36),
        ],
      ),
    );
  }
}

/// Skeleton list of session cards matching `StockSessionsListScreen`.
///
/// Pass [header] for full-screen initial loading, or omit it when switching
/// filter tabs or refreshing (`isQuerying == true`) so the real filter bar
/// remains visible.
class StockSessionsSkeletonList extends StatelessWidget {
  const StockSessionsSkeletonList({super.key, this.header});

  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonList(
      itemCount: 5,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxxxl,
      ),
      header: header,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, index) => _StockSessionSkeletonCard(index: index),
    );
  }
}

/// Skeleton matching `StockSessionsListScreen` (filter tabs + session cards).
class StockSessionsSkeletonView extends StatelessWidget {
  const StockSessionsSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StockSessionsSkeletonList(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StockFilterBarSkeleton(
            tabCount: 3,
            tabWidths: [64, 86, 82],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppSkeleton.line(width: 112, height: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _StockSessionSkeletonCard extends StatelessWidget {
  const _StockSessionSkeletonCard({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final titleWidth = index.isEven ? 156.0 : 128.0;
    return AppSkeletonCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppSkeleton.circle(size: 36),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSkeleton.line(width: titleWidth, height: 14),
                    const SizedBox(height: AppSpacing.xs),
                    const AppSkeleton.line(width: 104, height: 11),
                  ],
                ),
              ),
              const AppSkeleton(
                width: 66,
                height: 24,
                borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const AppSkeleton(
            height: 6,
            borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppSkeleton.line(width: 84, height: 11),
              AppSkeleton.line(width: 72, height: 11),
            ],
          ),
        ],
      ),
    );
  }
}

/// Skeleton list of stock items matching `StockCountSessionScreen` rows.
///
/// Pass [header] for full-screen initial loading, or omit it when switching
/// filter tabs (`isQuerying == true`) so the real header and tabs remain visible.
class StockItemsSkeletonList extends StatelessWidget {
  const StockItemsSkeletonList({super.key, this.header});

  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonList(
      itemCount: 6,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxxl,
      ),
      header: header,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, index) => _StockItemSkeletonCard(index: index),
    );
  }
}

/// Skeleton matching `StockCountSessionScreen` (summary header + unit tabs +
/// filter tabs + item cards).
class StockSessionDetailSkeletonView extends StatelessWidget {
  const StockSessionDetailSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return StockItemsSkeletonList(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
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
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppSkeleton.line(width: 164, height: 12),
                AppSkeleton.line(width: 56, height: 12),
              ],
            ),
          ),
          const AppSkeletonTabs(
            tabCount: 3,
            tabWidths: [72, 72, 76],
            height: 30,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
          ),
          const _StockFilterBarSkeleton(
            tabCount: 4,
            tabWidths: [60, 76, 84, 72],
          ),
        ],
      ),
    );
  }
}

class _StockItemSkeletonCard extends StatelessWidget {
  const _StockItemSkeletonCard({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final titleWidth = switch (index % 3) {
      0 => 164.0,
      1 => 132.0,
      _ => 182.0,
    };
    return AppSkeletonCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton.line(width: titleWidth, height: 14),
                const SizedBox(height: AppSpacing.xs),
                const AppSkeleton.line(width: 128, height: 11),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppSkeleton(
                width: 64,
                height: 24,
                borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
              ),
              SizedBox(height: AppSpacing.xs),
              AppSkeleton.line(width: 48, height: 11),
            ],
          ),
        ],
      ),
    );
  }
}

/// Responsive grid skeleton matching `QuickCountGridTile` items during filter
/// tab switching (`isQuerying == true`) or full-screen loading.
class StockQuickCountSkeletonGrid extends StatelessWidget {
  const StockQuickCountSkeletonGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonView(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount = constraints.maxWidth >= 600 ? 3 : 2;
          return GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisExtent: 126,
            ),
            itemCount: crossAxisCount * 4,
            itemBuilder: (_, index) => AppSkeletonCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppSkeleton.line(
                        width: index.isEven ? 118 : 96,
                        height: 13,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const AppSkeleton.line(width: 78, height: 10),
                    ],
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AppSkeleton(
                        width: 56,
                        height: 24,
                        borderRadius: BorderRadius.all(
                          Radius.circular(AppRadius.full),
                        ),
                      ),
                      AppSkeleton.circle(size: 30),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton matching `QuickCountScreen` (summary + unit tabs + filter tabs +
/// responsive item grid).
class StockQuickCountSkeletonView extends StatelessWidget {
  const StockQuickCountSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSkeletonView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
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
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppSkeleton.line(width: 152, height: 12),
                    AppSkeleton.line(width: 60, height: 12),
                  ],
                ),
              ),
              const AppSkeletonTabs(
                tabCount: 3,
                tabWidths: [72, 72, 76],
                height: 30,
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  0,
                ),
              ),
              const _StockFilterBarSkeleton(
                tabCount: 4,
                tabWidths: [60, 76, 84, 72],
              ),
            ],
          ),
        ),
        const Expanded(child: StockQuickCountSkeletonGrid()),
      ],
    );
  }
}

/// Skeleton matching `StockComparisonScreen` (optional progress banner +
/// summary card + filter tabs + side-by-side comparison cards).
class StockComparisonSkeletonView extends StatelessWidget {
  const StockComparisonSkeletonView({super.key, this.progress});

  final StockOperationProgress? progress;

  @override
  Widget build(BuildContext context) {
    final list = AppSkeletonList(
      itemCount: 5,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxxl,
      ),
      header: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              0,
            ),
            child: AppSkeletonCard(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _ComparisonKpiSkeleton(),
                  _ComparisonKpiSkeleton(),
                  _ComparisonKpiSkeleton(),
                ],
              ),
            ),
          ),
          _StockFilterBarSkeleton(
            tabCount: 4,
            tabWidths: [60, 78, 74, 84],
          ),
        ],
      ),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, index) => AppSkeletonCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppSkeleton.line(
                  width: index.isEven ? 156 : 128,
                  height: 14,
                ),
                const AppSkeleton(
                  width: 62,
                  height: 22,
                  borderRadius: BorderRadius.all(
                    Radius.circular(AppRadius.full),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            const AppSkeleton.line(width: 108, height: 11),
            const SizedBox(height: AppSpacing.md),
            const Row(
              children: [
                Expanded(
                  child: AppSkeleton(
                    height: 36,
                    borderRadius: BorderRadius.all(
                      Radius.circular(AppRadius.md),
                    ),
                  ),
                ),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppSkeleton(
                    height: 36,
                    borderRadius: BorderRadius.all(
                      Radius.circular(AppRadius.md),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (progress == null) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StockOperationProgressBanner(progress: progress, isMerge: false),
        Expanded(child: list),
      ],
    );
  }
}

class _ComparisonKpiSkeleton extends StatelessWidget {
  const _ComparisonKpiSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        AppSkeleton.line(width: 44, height: 16),
        SizedBox(height: AppSpacing.xs),
        AppSkeleton.line(width: 56, height: 11),
      ],
    );
  }
}
