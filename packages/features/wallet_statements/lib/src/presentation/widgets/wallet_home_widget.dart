import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';
import '../../locator.dart';
import '../import/wallet_import_task_manager.dart';
import '../screens/wallet_import_screen.dart';
import '../wallet_statements_routes.dart';

/// Home widget contributed by `feature_wallet_statements` to `HomeScreen`.
///
/// Displays a modern fintech-style statistics summary (accounts, transactions,
/// currencies, proportional breakdown by account kind, and date coverage).
final HomeWidgetEntry walletStatementsHomeWidget = HomeWidgetEntry(
  id: 'wallet_statements_summary',
  slot: HomeWidgetSlot.body,
  order: 10,
  builder: (_) => const _WalletStatementsHomeCard(),
);

class _WalletStatementsHomeCard extends StatefulWidget {
  const _WalletStatementsHomeCard();

  @override
  State<_WalletStatementsHomeCard> createState() =>
      _WalletStatementsHomeCardState();
}

class _WalletStatementsHomeCardState extends State<_WalletStatementsHomeCard> {
  WalletLedgerSnapshot? _snapshot;
  bool _loading = true;
  StreamSubscription<AppShellTab>? _tabSubscription;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _tabSubscription = AppTabRefreshScope.maybeOf(context)?.listen((tab) {
      if (tab == AppShellTab.home && mounted) {
        _loadStats();
      }
    });
    WalletImportTaskManager.instance.addListener(_onImportTaskChanged);
  }

  @override
  void dispose() {
    unawaited(_tabSubscription?.cancel());
    WalletImportTaskManager.instance.removeListener(_onImportTaskChanged);
    super.dispose();
  }

  void _onImportTaskChanged() {
    final task = WalletImportTaskManager.instance.currentTask;
    if (task != null && !task.isRunning && mounted) {
      _loadStats();
    }
  }

  Future<void> _openWalletStatements() async {
    await context.push(WalletStatementsRoutes.root);
    if (mounted) {
      await _loadStats();
    }
  }

  Future<void> _loadStats() async {
    if (!getIt.isRegistered<WalletStatementsRepository>()) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final snapshot = await getIt<WalletStatementsRepository>().loadSnapshot(
        limit: 0,
      );
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  static String _fmtDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.year}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final sem = context.semanticColors;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    if (_loading) {
      return const _WalletHomeSkeletonCard();
    }

    final snap = _snapshot;
    final cov = snap?.coverage;
    final hasData = snap != null && snap.totalTransactionsCount > 0;
    final periodText =
        (cov != null &&
            cov.firstTransactionDate != null &&
            cov.lastTransactionDate != null)
        ? '${_fmtDate(cov.firstTransactionDate!)} → ${_fmtDate(cov.lastTransactionDate!)}'
        : null;

    final pointsCount = snap?.countsByKind[AccountKind.point] ?? 0;
    final subscribersCount = snap?.countsByKind[AccountKind.subscriber] ?? 0;
    final otherCount = snap?.countsByKind[AccountKind.other] ?? 0;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: _openWalletStatements,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Center(
                  child: FaIcon(
                    FontAwesomeIcons.wallet,
                    size: AppIconSize.md,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.walletStatementsTitle,
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    if (periodText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FaIcon(
                              FontAwesomeIcons.calendarDays,
                              size: 10,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                periodText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        l10n.walletStatementsEmptyTitle,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Center(
                  child: FaIcon(
                    isRtl
                        ? FontAwesomeIcons.chevronLeft
                        : FontAwesomeIcons.chevronRight,
                    size: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (!hasData) ...[
            Text(
              l10n.walletStatementsEmptyMessage,
              style: context.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.walletStatementsImportExcel,
              icon: FontAwesomeIcons.fileImport,
              expand: true,
              onPressed: () async {
                await WalletImportScreen.open(
                  context,
                  onImportCompleted: _loadStats,
                );
              },
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    icon: FontAwesomeIcons.users,
                    label: l10n.walletStatementsAccountsLabel,
                    value: '${snap.totalAccountsCount}',
                    accent: scheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _KpiCard(
                    icon: FontAwesomeIcons.arrowRightArrowLeft,
                    label: l10n.walletStatementsTransactionsLabel,
                    value: '${snap.totalTransactionsCount}',
                    accent: sem.success,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _KpiCard(
                    icon: FontAwesomeIcons.coins,
                    label: l10n.walletStatementsCurrencyLabel,
                    value: '${snap.currencies.length}',
                    accent: sem.warning,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _AccountDistributionBar(
              pointsCount: pointsCount,
              subscribersCount: subscribersCount,
              otherCount: otherCount,
              pointsLabel: l10n.walletStatementsKindPoint,
              subscribersLabel: l10n.walletStatementsKindSubscriber,
              otherLabel: l10n.walletStatementsKindOther,
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final FaIconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(child: FaIcon(icon, size: 14, color: accent)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountDistributionBar extends StatelessWidget {
  const _AccountDistributionBar({
    required this.pointsCount,
    required this.subscribersCount,
    required this.otherCount,
    required this.pointsLabel,
    required this.subscribersLabel,
    required this.otherLabel,
  });

  final int pointsCount;
  final int subscribersCount;
  final int otherCount;
  final String pointsLabel;
  final String subscribersLabel;
  final String otherLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final sem = context.semanticColors;
    final total = pointsCount + subscribersCount + otherCount;

    final pointsColor = scheme.primary;
    final subsColor = sem.success;
    final otherColor = scheme.tertiary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.3),
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (total > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: SizedBox(
                height: 7,
                child: Row(
                  children: [
                    if (pointsCount > 0)
                      Expanded(
                        flex: pointsCount,
                        child: Container(color: pointsColor),
                      ),
                    if (subscribersCount > 0)
                      Expanded(
                        flex: subscribersCount,
                        child: Container(color: subsColor),
                      ),
                    if (otherCount > 0)
                      Expanded(
                        flex: otherCount,
                        child: Container(color: otherColor),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _LegendItem(
                color: pointsColor,
                label: pointsLabel,
                count: pointsCount,
              ),
              _LegendItem(
                color: subsColor,
                label: subscribersLabel,
                count: subscribersCount,
              ),
              _LegendItem(
                color: otherColor,
                label: otherLabel,
                count: otherCount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.count,
  });

  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label ',
          style: context.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        Text(
          '$count',
          style: context.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _WalletHomeSkeletonCard extends StatelessWidget {
  const _WalletHomeSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return const AppSkeletonView(
      child: AppSkeletonCard(
        padding: EdgeInsets.all(AppSpacing.lg),
        borderRadius: AppRadius.xl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppSkeleton(
                  width: 44,
                  height: 44,
                  borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppSkeleton.line(width: 132, height: 15),
                      SizedBox(height: AppSpacing.xs),
                      AppSkeleton(
                        width: 160,
                        height: 18,
                        borderRadius: BorderRadius.all(
                          Radius.circular(AppRadius.full),
                        ),
                      ),
                    ],
                  ),
                ),
                AppSkeleton.circle(size: 34),
              ],
            ),
            SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: AppSkeleton(
                    height: 84,
                    borderRadius: BorderRadius.all(
                      Radius.circular(AppRadius.lg),
                    ),
                  ),
                ),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppSkeleton(
                    height: 84,
                    borderRadius: BorderRadius.all(
                      Radius.circular(AppRadius.lg),
                    ),
                  ),
                ),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppSkeleton(
                    height: 84,
                    borderRadius: BorderRadius.all(
                      Radius.circular(AppRadius.lg),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.md),
            AppSkeleton(
              height: 44,
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
            ),
          ],
        ),
      ),
    );
  }
}
