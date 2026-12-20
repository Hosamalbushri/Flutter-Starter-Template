import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';
import '../../locator.dart';
import '../bloc/wallet_statements_bloc.dart';
import '../bloc/wallet_statements_event.dart';
import '../bloc/wallet_statements_state.dart';
import '../import/wallet_import_task_manager.dart';
import '../wallet_statements_routes.dart';
import '../widgets/add_wallet_transaction_sheet.dart';
import 'account_statement_detail_screen.dart';
import 'wallet_import_screen.dart';

/// Main screen for importing mobile wallet Excel statements and inspecting
/// persisted counterparty account statements, matching `stock_count`'s
/// pinned summary header, collapsible [AppSearchFilterBar], search-scope
/// segmented strip, filter tabs with live counts, and ObjectBox pagination.
class WalletStatementsScreen extends StatelessWidget {
  const WalletStatementsScreen({super.key, this.bloc});

  final WalletStatementsBloc? bloc;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<WalletStatementsBloc>(
      create: (_) =>
          (bloc ?? getIt<WalletStatementsBloc>())
            ..add(const WalletStatementsLoadRequested()),
      child: const _WalletStatementsView(),
    );
  }
}

class _WalletStatementsView extends StatefulWidget {
  const _WalletStatementsView();

  @override
  State<_WalletStatementsView> createState() => _WalletStatementsViewState();
}

class _WalletStatementsViewState extends State<_WalletStatementsView> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _collapseSearchNotifier = ValueNotifier<bool>(
    false,
  );
  StreamSubscription<AppShellTab>? _tabSubscription;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _tabSubscription = AppTabRefreshScope.maybeOf(context)?.listen((_) {
      if (mounted) {
        context.read<WalletStatementsBloc>().add(
          const WalletStatementsLoadRequested(),
        );
      }
    });
  }

  @override
  void dispose() {
    unawaited(_tabSubscription?.cancel());
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _collapseSearchNotifier.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;

    // Collapse search input smoothly when scrolled down, matching stock_count.
    final shouldCollapse = pos.pixels > 24 && _searchController.text.isEmpty;
    if (_collapseSearchNotifier.value != shouldCollapse) {
      _collapseSearchNotifier.value = shouldCollapse;
    }

    if (pos.pixels >= pos.maxScrollExtent - 200) {
      final state = context.read<WalletStatementsBloc>().state;
      if (state is WalletStatementsLoaded &&
          state.snapshot.hasMore &&
          !state.isLoadingMore) {
        context.read<WalletStatementsBloc>().add(
          const WalletStatementsNextPageRequested(),
        );
      }
    }
  }

  Future<void> _openImportScreen(BuildContext context) async {
    final bloc = context.read<WalletStatementsBloc>();
    await WalletImportScreen.open(
      context,
      onImportCompleted: () {
        if (!bloc.isClosed) {
          bloc.add(const WalletStatementsLoadRequested());
        }
      },
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: l10n.walletStatementsClearConfirmTitle,
      message: l10n.walletStatementsClearConfirmMessage,
      confirmLabel: l10n.walletStatementsClearAll,
      cancelLabel: MaterialLocalizations.of(context).cancelButtonLabel,
    );
    if (confirmed && context.mounted) {
      context.read<WalletStatementsBloc>().add(
        const WalletStatementsClearRequested(),
      );
    }
  }

  void _openDetails(
    BuildContext context,
    AccountStatement statement,
    List<AccountStatement> allAccountStatements,
  ) {
    final bloc = context.read<WalletStatementsBloc>();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.pushNamed(
        WalletStatementsRoutes.detailsName,
        extra: WalletStatementDetailsExtra(statement: statement, bloc: bloc),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: AccountStatementDetailScreen(
            statement: statement,
            allAccountStatements: allAccountStatements,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<WalletStatementsBloc, WalletStatementsState>(
      listenWhen: (prev, curr) =>
          curr is WalletStatementsLoaded &&
          curr.effect != null &&
          (prev is! WalletStatementsLoaded ||
              prev.effect?.id != curr.effect?.id),
      listener: (context, state) {
        if (state is! WalletStatementsLoaded) return;
        switch (state.effect) {
          case WalletStatementsImportedEffect(:final summary):
            final baseMsg = l10n.walletStatementsImportSummary(
              summary.newTransactionsCount,
              summary.duplicatesSkippedCount,
            );
            final failedCount = summary.failedFiles.length;
            AppSnackbar.show(
              context,
              message: failedCount > 0
                  ? '$baseMsg (${l10n.walletStatementsImportFailedFiles(failedCount)})'
                  : baseMsg,
              variant: failedCount > 0
                  ? AppSnackbarVariant.warning
                  : AppSnackbarVariant.success,
            );
          case WalletStatementsImportCancelledEffect():
            AppSnackbar.show(
              context,
              message: l10n.walletStatementsImportCancelledMessage,
              variant: AppSnackbarVariant.info,
            );
          case WalletStatementsManualTxSavedEffect():
            AppSnackbar.show(
              context,
              message: l10n.walletStatementsManualTxSavedMessage,
              variant: AppSnackbarVariant.success,
            );
          case WalletStatementsTxReassignedEffect():
            AppSnackbar.show(
              context,
              message: l10n.walletStatementsTxReassignedMessage,
              variant: AppSnackbarVariant.success,
            );
          case WalletStatementsErrorEffect(:final message):
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
          case null:
            break;
        }
      },
      builder: (context, state) {
        final hasData =
            state is WalletStatementsLoaded &&
            state.snapshot.totalTransactionsCount > 0;

        return AppScaffold(
          title: l10n.walletStatementsTitle,
          padding: EdgeInsets.zero,
          actions: [
            PopupMenuButton<String>(
              icon: const FaIcon(
                FontAwesomeIcons.ellipsisVertical,
                size: AppIconSize.md,
              ),
              onSelected: (action) {
                switch (action) {
                  case 'import':
                    _openImportScreen(context);
                  case 'add_tx':
                    AddWalletTransactionSheet.show(context);
                  case 'clear_all':
                    _confirmClear(context);
                }
              },
              itemBuilder: (menuCtx) => [
                PopupMenuItem<String>(
                  value: 'import',
                  child: Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.fileImport,
                        size: AppIconSize.sm,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text(l10n.walletStatementsImportTooltip)),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'add_tx',
                  child: Row(
                    children: [
                      const FaIcon(FontAwesomeIcons.plus, size: AppIconSize.sm),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text(l10n.walletStatementsAddTxTooltip)),
                    ],
                  ),
                ),
                if (hasData)
                  PopupMenuItem<String>(
                    value: 'clear_all',
                    child: Row(
                      children: [
                        FaIcon(
                          FontAwesomeIcons.trashCan,
                          size: AppIconSize.sm,
                          color: context.colorScheme.error,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.walletStatementsClearAll,
                            style: TextStyle(color: context.colorScheme.error),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          floatingActionButton: hasData
              ? FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => _openImportScreen(context),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.walletStatementsImportExcel),
                )
              : null,
          body: ListenableBuilder(
            listenable: WalletImportTaskManager.instance,
            builder: (context, _) {
              final bgTask = WalletImportTaskManager.instance.currentTask;
              final showBgBanner = bgTask != null && bgTask.isRunning;
              final showBlocBanner =
                  state is WalletStatementsLoaded && state.isImporting;
              return Column(
                children: [
                  if (showBgBanner)
                    InkWell(
                      onTap: () => _openImportScreen(context),
                      child: _ImportProgressBanner(
                        progress: bgTask.progress,
                        onCancel: WalletImportTaskManager.instance.cancel,
                      ),
                    )
                  else if (showBlocBanner)
                    _ImportProgressBanner(
                      progress: state.importProgress,
                      onCancel: () => context.read<WalletStatementsBloc>().add(
                        const WalletStatementsImportCancelled(),
                      ),
                    ),
                  Expanded(child: _buildBody(context, state, l10n)),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    WalletStatementsState state,
    AppLocalizations l10n,
  ) {
    return switch (state) {
      WalletStatementsInitial() || WalletStatementsLoading() =>
        const _WalletAccountsSkeletonList(showHeader: true),
      WalletStatementsError(:final message) => AppErrorView(
        title: l10n.walletStatementsErrorTitle,
        message: message,
        retryLabel: l10n.walletStatementsRetry,
        onRetry: () => context.read<WalletStatementsBloc>().add(
          const WalletStatementsLoadRequested(),
        ),
      ),
      WalletStatementsLoaded(
        :final snapshot,
        :final selectedFilter,
        :final selectedCurrency,
        :final selectedSort,
        :final searchQuery,
        :final searchScope,
        :final isLoadingMore,
        :final isQuerying,
      ) =>
        _buildLoadedBody(
          context,
          l10n: l10n,
          snapshot: snapshot,
          selectedFilter: selectedFilter,
          selectedCurrency: selectedCurrency,
          selectedSort: selectedSort,
          searchQuery: searchQuery,
          searchScope: searchScope,
          isLoadingMore: isLoadingMore,
          isQuerying: isQuerying,
        ),
    };
  }

  Widget _buildLoadedBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required WalletLedgerSnapshot snapshot,
    required WalletAccountsFilter selectedFilter,
    required String? selectedCurrency,
    required WalletAccountsSort selectedSort,
    required String searchQuery,
    required WalletSearchScope searchScope,
    required bool isLoadingMore,
    required bool isQuerying,
  }) {
    if (snapshot.totalTransactionsCount == 0 &&
        selectedFilter == WalletAccountsFilter.all &&
        selectedCurrency == null &&
        searchQuery.isEmpty) {
      return AppEmptyView(
        title: l10n.walletStatementsEmptyTitle,
        message: l10n.walletStatementsEmptyMessage,
        action: AppButton(
          label: l10n.walletStatementsChooseFiles,
          onPressed: () => _openImportScreen(context),
        ),
      );
    }

    final successColor = context.semanticColors.success;
    final groupedAccounts = _groupStatementsByAccount(snapshot.statements);
    final bloc = context.read<WalletStatementsBloc>();

    return Column(
      children: [
        _WalletSummaryHeader(
          transactionCount: snapshot.totalTransactionsCount,
          accountCount: snapshot.totalAccountsCount,
          currencyCount: snapshot.currencies.length,
        ),
        AppSearchFilterBar<WalletAccountsFilter, WalletAccountsSort>(
          searchController: _searchController,
          searchHint: l10n.walletStatementsSearchHint,
          collapsibleSearch: true,
          collapseSearchListenable: _collapseSearchNotifier,
          searchScopeWidget: _SearchScopeSegmentedStrip(
            selected: searchScope,
            onChanged: (scope) =>
                bloc.add(WalletStatementsSearchScopeChanged(scope)),
            labels: {
              WalletSearchScope.all: l10n.walletStatementsAllKinds,
              WalletSearchScope.name: l10n.walletStatementsSortNameAsc
                  .split(' ')
                  .first,
              WalletSearchScope.accountId: l10n.walletStatementsAccountsLabel,
            },
          ),
          onSearchChanged: (q) => bloc.add(WalletStatementsSearchChanged(q)),
          onSearchClear: () {
            _searchController.clear();
            bloc.add(const WalletStatementsSearchChanged(''));
          },
          filters: [
            AppFilterItem<WalletAccountsFilter>(
              value: WalletAccountsFilter.all,
              label: l10n.walletStatementsAllKinds,
              count: snapshot.totalAccountsCount,
              icon: FontAwesomeIcons.layerGroup,
            ),
            for (final filter in const [
              WalletAccountsFilter.point,
              WalletAccountsFilter.subscriber,
              WalletAccountsFilter.other,
            ])
              AppFilterItem<WalletAccountsFilter>(
                value: filter,
                label: _labelForKind(l10n, filter.toAccountKind()!),
                count: snapshot.countsByKind[filter.toAccountKind()] ?? 0,
                icon: _faIconForKind(filter.toAccountKind()!),
              ),
          ],
          selectedFilter: selectedFilter,
          defaultFilter: WalletAccountsFilter.all,
          onFilterChanged: (filter) =>
              bloc.add(WalletStatementsFilterChanged(filter)),
          sortOptions: [
            AppSortOption(
              value: WalletAccountsSort.highestVolumeDesc,
              label: l10n.walletStatementsSortHighestVolume,
              icon: FontAwesomeIcons.arrowDownWideShort,
            ),
            AppSortOption(
              value: WalletAccountsSort.recentFirst,
              label: l10n.walletStatementsSortRecent,
              icon: FontAwesomeIcons.clockRotateLeft,
            ),
            AppSortOption(
              value: WalletAccountsSort.nameAsc,
              label: l10n.walletStatementsSortNameAsc,
              icon: FontAwesomeIcons.arrowDownAZ,
            ),
            AppSortOption(
              value: WalletAccountsSort.mostTransactionsDesc,
              label: l10n.walletStatementsSortMostTransactions,
              icon: FontAwesomeIcons.listOl,
            ),
          ],
          selectedSort: selectedSort,
          defaultSort: WalletAccountsSort.highestVolumeDesc,
          onSortChanged: (sort) => bloc.add(WalletStatementsSortChanged(sort)),
          resultsCountText: '${groupedAccounts.length}',
          onResetAll: () {
            _searchController.clear();
            bloc.add(const WalletStatementsLoadRequested());
          },
        ),
        if (snapshot.coverage.hasData || snapshot.coverage.lastImportAt != null)
          _LedgerCoverageStrip(coverage: snapshot.coverage),
        Expanded(
          child: isQuerying
              ? const _WalletAccountsSkeletonList(showHeader: false)
              : groupedAccounts.isEmpty
              ? AppEmptyView(message: l10n.walletStatementsNoMatches)
              : ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xxxxl + AppSpacing.xxl,
                  ),
                  itemCount: groupedAccounts.length + (isLoadingMore ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    if (index >= groupedAccounts.length) {
                      return const Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: Center(child: AppLoading(size: AppIconSize.md)),
                      );
                    }
                    final group = groupedAccounts[index];
                    final stmt = group.primary;
                    final totalTxCount = group.totalTransactionsCount;
                    return AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      onTap: () =>
                          _openDetails(context, stmt, group.statements),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                context.colorScheme.primaryContainer,
                            foregroundColor:
                                context.colorScheme.onPrimaryContainer,
                            child: FaIcon(
                              _faIconForKind(stmt.account.kind),
                              size: AppIconSize.sm,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stmt.account.displayName,
                                  style: context.textTheme.titleSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  '${_labelForKind(l10n, stmt.account.kind)} • ${stmt.account.normalizedId} • ${l10n.walletStatementsMovementsCount(totalTxCount)}',
                                  style: context.textTheme.bodySmall?.copyWith(
                                    color: context.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AccountNormalizer.formatAmount(stmt.netBalance),
                                style: context.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: stmt.netBalance >= 0
                                      ? successColor
                                      : context.colorScheme.error,
                                ),
                              ),
                              Text(
                                group.statements.length > 1
                                    ? l10n.walletStatementsCurrenciesCount(
                                        group.statements.length,
                                      )
                                    : stmt.currency,
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Skeleton list matching the wallet accounts page, tabs, and account cards.
class _WalletAccountsSkeletonList extends StatelessWidget {
  const _WalletAccountsSkeletonList({required this.showHeader});

  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonList(
      itemCount: 7,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxxxl + AppSpacing.xxl,
      ),
      header: showHeader ? const _WalletPageSkeletonHeader() : null,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, index) => _WalletAccountSkeletonCard(index: index),
    );
  }
}

class _WalletPageSkeletonHeader extends StatelessWidget {
  const _WalletPageSkeletonHeader();

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Matches _WalletSummaryHeader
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
              AppSkeleton.line(width: 176, height: 12),
              AppSkeleton.line(width: 64, height: 12),
            ],
          ),
        ),
        // Matches collapsed AppSearchFilterBar (tabs + divider + search + sort)
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              const Expanded(
                child: AppSkeletonTabs(
                  tabCount: 4,
                  tabWidths: [68, 76, 84, 72],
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
        ),
        // Matches _LedgerCoverageStrip
        Container(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            0,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: const Row(
            children: [
              AppSkeleton.circle(size: 14),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: AppSkeleton.line(height: 11)),
              SizedBox(width: AppSpacing.xxl),
            ],
          ),
        ),
      ],
    );
  }
}

class _WalletAccountSkeletonCard extends StatelessWidget {
  const _WalletAccountSkeletonCard({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final titleWidth = switch (index % 3) {
      0 => 152.0,
      1 => 124.0,
      _ => 170.0,
    };
    final subtitleWidth = switch (index % 3) {
      0 => 196.0,
      1 => 168.0,
      _ => 184.0,
    };
    final amountWidth = index.isEven ? 74.0 : 60.0;

    return AppSkeletonCard(
      child: Row(
        children: [
          const AppSkeleton.circle(size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton.line(width: titleWidth, height: 14),
                const SizedBox(height: AppSpacing.xs),
                AppSkeleton.line(width: subtitleWidth, height: 11),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppSkeleton.line(width: amountWidth, height: 14),
              const SizedBox(height: AppSpacing.xs),
              const AppSkeleton.line(width: 44, height: 11),
            ],
          ),
        ],
      ),
    );
  }
}

/// Compact pinned KPI header matching `StockCountSummaryHeader`.
class _WalletSummaryHeader extends StatelessWidget {
  const _WalletSummaryHeader({
    required this.transactionCount,
    required this.accountCount,
    required this.currencyCount,
  });

  final int transactionCount;
  final int accountCount;
  final int currencyCount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              '${l10n.walletStatementsAccountsLabel}: $accountCount • ${l10n.walletStatementsTransactionsLabel}: $transactionCount',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '${l10n.walletStatementsCurrencyLabel}: $currencyCount',
            style: context.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchScopeSegmentedStrip extends StatelessWidget {
  const _SearchScopeSegmentedStrip({
    required this.selected,
    required this.onChanged,
    required this.labels,
  });

  final WalletSearchScope selected;
  final ValueChanged<WalletSearchScope> onChanged;
  final Map<WalletSearchScope, String> labels;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in labels.entries) ...[
            ChoiceChip(
              label: Text(entry.value),
              selected: selected == entry.key,
              onSelected: (isSelected) {
                if (isSelected) onChanged(entry.key);
              },
              visualDensity: VisualDensity.compact,
              selectedColor: scheme.primaryContainer,
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

FaIconData _faIconForKind(AccountKind kind) => switch (kind) {
  AccountKind.point => FontAwesomeIcons.store,
  AccountKind.subscriber => FontAwesomeIcons.user,
  AccountKind.other => FontAwesomeIcons.layerGroup,
};

String _labelForKind(AppLocalizations l10n, AccountKind kind) => switch (kind) {
  AccountKind.point => l10n.walletStatementsKindPoint,
  AccountKind.subscriber => l10n.walletStatementsKindSubscriber,
  AccountKind.other => l10n.walletStatementsKindOther,
};

class _GroupedAccountEntry {
  _GroupedAccountEntry(this.statements);

  final List<AccountStatement> statements;

  AccountStatement get primary => statements.first;

  int get totalTransactionsCount =>
      statements.fold<int>(0, (sum, s) => sum + s.transactionCount);
}

List<_GroupedAccountEntry> _groupStatementsByAccount(
  List<AccountStatement> statements,
) {
  final byKey = <String, List<AccountStatement>>{};
  for (final stmt in statements) {
    byKey.putIfAbsent(stmt.account.key, () => []).add(stmt);
  }
  return [for (final group in byKey.values) _GroupedAccountEntry(group)];
}

class _ImportProgressBanner extends StatelessWidget {
  const _ImportProgressBanner({required this.progress, required this.onCancel});

  final DocumentProgress? progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final p = progress;
    final label = switch (p?.phase) {
      DocumentPhase.parsing => l10n.walletStatementsImportPhaseParsing(
        (p?.current ?? 0) + 1,
        p?.total ?? 1,
      ),
      DocumentPhase.committing => l10n.walletStatementsImportPhaseCommitting,
      _ => l10n.walletStatementsImportPhaseReading,
    };
    final subtitle = p?.message;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: context.textTheme.labelLarge),
                    if (subtitle != null && subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
                onPressed: onCancel,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LinearProgressIndicator(value: p?.fraction),
        ],
      ),
    );
  }
}

class _LedgerCoverageStrip extends StatelessWidget {
  const _LedgerCoverageStrip({required this.coverage});

  final WalletLedgerCoverage coverage;

  static String _fmtDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.year}';

  static String _fmtDateTime(DateTime dt) =>
      '${_fmtDate(dt)} '
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final parts = <String>[];
    if (coverage.firstTransactionDate != null &&
        coverage.lastTransactionDate != null) {
      parts.add(
        l10n.walletStatementsCoveragePeriodShort(
          _fmtDate(coverage.firstTransactionDate!),
          _fmtDate(coverage.lastTransactionDate!),
        ),
      );
    }
    if (coverage.lastImportAt != null) {
      parts.add(
        l10n.walletStatementsLastImportShort(
          _fmtDateTime(coverage.lastImportAt!),
        ),
      );
    }
    if (parts.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.date_range_rounded, size: 15, color: scheme.primary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              parts.join('  •  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
