import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:rev_sync/rev_sync.dart';

import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_merge_compare.dart';
import '../../locator.dart';
import '../bloc/stock_sessions/stock_sessions_bloc.dart';
import '../bloc/stock_sessions/stock_sessions_event.dart';
import '../bloc/stock_sessions/stock_sessions_state.dart';
import '../stock_count_routes.dart';
import '../widgets/stock_background_operations_banner.dart';
import '../widgets/stock_progress_bar.dart';
import '../widgets/stock_search_filter_bar.dart';
import '../widgets/stock_skeletons.dart';
import '../widgets/stock_status_badge.dart';
import 'stock_count_session_screen.dart';

enum _SessionsPhase { loading, failure, loaded }

typedef _SessionsScaffoldSlice = ({
  _SessionsPhase phase,
  bool isSelectionMode,
  int selectedCount,
  SyncStatus syncStatus,
  bool isSyncing,
  bool isMerging,
  StockOperationProgress? mergeProgress,
  bool hasVisibleSessions,
});

typedef _SessionsFilterBarSlice = ({
  String searchQuery,
  StockSessionsFilter filter,
  StockSessionsSort sort,
  int totalCount,
  int activeCount,
  int completedCount,
  int visibleCount,
});

typedef _SessionsListSlice = ({
  List<StockCountSession> sessions,
  List<StockCountSession> visibleSessions,
  Set<String> selectedSessionIds,
  bool isSelectionMode,
  bool isQuerying,
});

class StockSessionsListScreen extends StatelessWidget {
  const StockSessionsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<StockSessionsBloc>()..add(const StockSessionsLoadRequested()),
      child: const _StockSessionsListView(),
    );
  }
}

class _StockSessionsListView extends StatefulWidget {
  const _StockSessionsListView();

  @override
  State<_StockSessionsListView> createState() => _StockSessionsListViewState();
}

class _StockSessionsListViewState extends State<_StockSessionsListView> {
  int _lastHandledEffectId = 0;
  StreamSubscription<AppShellTab>? _tabSubscription;

  @override
  void initState() {
    super.initState();
    _tabSubscription = AppTabRefreshScope.maybeOf(context)?.listen((_) {
      if (mounted) {
        context.read<StockSessionsBloc>().add(
          const StockSessionsLoadRequested(),
        );
      }
    });
  }

  @override
  void dispose() {
    unawaited(_tabSubscription?.cancel());
    super.dispose();
  }

  Future<void> _openCreateSheet(BuildContext context) async {
    final l10n = context.l10n;
    final result = await _showSessionFormSheet(
      context,
      sheetTitle: l10n.stockCountNewSession,
      confirmLabel: l10n.stockCountNewSession,
    );
    if (result != null && context.mounted) {
      context.read<StockSessionsBloc>().add(
        StockSessionCreated(
          title: result.title,
          warehouseName: result.warehouse,
        ),
      );
    }
  }

  Future<void> _openMergeSheet(BuildContext context) async {
    final l10n = context.l10n;
    final state = context.read<StockSessionsBloc>().state;
    if (state is! StockSessionsLoaded) return;
    final first = state.sessions
        .where((s) => state.selectedSessionIds.contains(s.id))
        .firstOrNull;
    final input = await _showSessionFormSheet(
      context,
      sheetTitle: l10n.stockCountMergeSessions,
      initialTitle:
          '${l10n.stockCountMergeSessions} (${state.selectedSessionIds.length})',
      initialWarehouse: first?.warehouseName ?? '',
      confirmLabel: l10n.stockCountMergeSessions,
    );
    if (input != null && context.mounted) {
      context.read<StockSessionsBloc>().add(
        StockSessionsMerged(
          title: input.title,
          warehouseName: input.warehouse,
        ),
      );
    }
  }

  Future<({String title, String warehouse})?> _showSessionFormSheet(
    BuildContext context, {
    required String sheetTitle,
    required String confirmLabel,
    String initialTitle = '',
    String initialWarehouse = '',
  }) {
    final l10n = context.l10n;
    return showModalBottomSheet<({String title, String warehouse})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        return _SessionFormBottomSheet(
          sheetTitle: sheetTitle,
          confirmLabel: confirmLabel,
          titleLabel: l10n.stockCountSessionTitle,
          warehouseLabel: l10n.stockCountWarehouse,
          cancelLabel: l10n.commonCancel,
          titleRequiredError: l10n.stockCountSessionTitleRequired,
          warehouseRequiredError: l10n.stockCountWarehouseRequired,
          initialTitle: initialTitle,
          initialWarehouse: initialWarehouse,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return BlocListener<StockSessionsBloc, StockSessionsState>(
      listenWhen: (prev, curr) {
        if (ModalRoute.of(context)?.isCurrent != true) return false;
        if (curr is! StockSessionsLoaded || curr.effect == null) return false;
        return curr.effect!.id != _lastHandledEffectId;
      },
      listener: (context, state) {
        if (state is! StockSessionsLoaded || state.effect == null) return;
        final effect = state.effect!;
        _lastHandledEffectId = effect.id;

        switch (effect) {
          case StockSessionsUndoDeleteEffect(:final sessionTitle):
            AppSnackbar.show(
              context,
              message: l10n.stockCountUndoDelete(sessionTitle),
              duration: StockSessionsBloc.undoWindow,
              actionLabel: l10n.commonUndo,
              onAction: () {
                context.read<StockSessionsBloc>().add(
                  const StockSessionDeleteUndone(),
                );
              },
            );
          case StockSessionsMergedEffect(:final result):
            AppSnackbar.show(
              context,
              message: l10n.stockCountMergedSuccess(
                result.sourceSessionCount,
                result.overlappingItemsCount,
              ),
              variant: AppSnackbarVariant.success,
            );
            unawaited(
              context.push(StockCountRoutes.session(result.mergedSession.id)),
            );
          case StockSessionsErrorEffect(:final message):
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
        }
      },
      child:
          BlocSelector<
            StockSessionsBloc,
            StockSessionsState,
            _SessionsScaffoldSlice
          >(
            selector: (state) {
              return switch (state) {
                StockSessionsInitial() || StockSessionsLoading() => (
                  phase: _SessionsPhase.loading,
                  isSelectionMode: false,
                  selectedCount: 0,
                  syncStatus: SyncStatus.idle,
                  isSyncing: false,
                  isMerging: false,
                  mergeProgress: null,
                  hasVisibleSessions: false,
                ),
                StockSessionsFailure() => (
                  phase: _SessionsPhase.failure,
                  isSelectionMode: false,
                  selectedCount: 0,
                  syncStatus: SyncStatus.idle,
                  isSyncing: false,
                  isMerging: false,
                  mergeProgress: null,
                  hasVisibleSessions: false,
                ),
                StockSessionsLoaded() => (
                  phase: _SessionsPhase.loaded,
                  isSelectionMode: state.isSelectionMode,
                  selectedCount: state.selectedSessionIds.length,
                  syncStatus: state.syncStatus,
                  isSyncing: state.isSyncing,
                  isMerging: state.isMerging,
                  mergeProgress: state.mergeProgress,
                  hasVisibleSessions: state.visibleSessions.isNotEmpty,
                ),
              };
            },
            builder: (context, vm) {
              final syncSubtitle = vm.phase != _SessionsPhase.loaded
                  ? null
                  : switch (vm.syncStatus) {
                      SyncStatus.syncing => l10n.stockCountSyncing,
                      SyncStatus.error => l10n.stockCountSyncError,
                      SyncStatus.idle => l10n.stockCountSyncedLabel,
                    };

              return AppScaffold(
                title: vm.isSelectionMode
                    ? l10n.stockCountSelectedCount(vm.selectedCount)
                    : l10n.stockCountTitle,
                subtitle: vm.isSelectionMode ? null : syncSubtitle,
                padding: EdgeInsets.zero,
                actions: [
                  if (vm.phase == _SessionsPhase.loaded && vm.isSyncing)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: AppLoading(size: AppIconSize.md),
                    )
                  else
                    IconButton(
                      tooltip: l10n.stockCountSyncNow,
                      icon: const FaIcon(
                        FontAwesomeIcons.arrowsRotate,
                        size: AppIconSize.md,
                      ),
                      onPressed: vm.phase == _SessionsPhase.loaded
                          ? () => context.read<StockSessionsBloc>().add(
                              const StockSessionsSyncRequested(),
                            )
                          : null,
                    ),
                  IconButton(
                    tooltip: vm.isSelectionMode
                        ? l10n.commonCancel
                        : l10n.stockCountMergeSessions,
                    icon: FaIcon(
                      vm.isSelectionMode
                          ? FontAwesomeIcons.xmark
                          : FontAwesomeIcons.listCheck,
                      size: AppIconSize.md,
                    ),
                    onPressed: vm.isSelectionMode
                        ? () => context.read<StockSessionsBloc>().add(
                            const StockSessionSelectionCleared(),
                          )
                        : vm.hasVisibleSessions
                        ? () {
                            final state = context
                                .read<StockSessionsBloc>()
                                .state;
                            if (state is StockSessionsLoaded &&
                                state.visibleSessions.isNotEmpty) {
                              context.read<StockSessionsBloc>().add(
                                StockSessionSelectionToggled(
                                  state.visibleSessions.first.id,
                                ),
                              );
                            }
                          }
                        : null,
                  ),
                ],
                floatingActionButton: vm.isSelectionMode
                    ? null
                    : FloatingActionButton.extended(
                        onPressed: () => _openCreateSheet(context),
                        icon: const FaIcon(
                          FontAwesomeIcons.plus,
                          size: AppIconSize.md,
                        ),
                        label: Text(l10n.stockCountNewSession),
                      ),
                bottomNavigationBar: vm.isSelectionMode
                    ? _ContextualSelectionBar(
                        selectedCount: vm.selectedCount,
                        onCompare: !vm.isMerging && vm.selectedCount == 2
                            ? () {
                                final state = context
                                    .read<StockSessionsBloc>()
                                    .state;
                                if (state is! StockSessionsLoaded) return;
                                final ids = state.selectedSessionIds.toList();
                                context.read<StockSessionsBloc>().add(
                                  const StockSessionSelectionCleared(),
                                );
                                unawaited(
                                  context.push(
                                    StockCountRoutes.compare(ids[0], ids[1]),
                                  ),
                                );
                              }
                            : null,
                        onMerge: !vm.isMerging && vm.selectedCount >= 2
                            ? () => _openMergeSheet(context)
                            : null,
                        onClear: vm.isMerging
                            ? () {}
                            : () => context.read<StockSessionsBloc>().add(
                                const StockSessionSelectionCleared(),
                              ),
                      )
                    : null,
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StockBackgroundOperationsBanner(
                      onOpenMergedSession: (sessionId) {
                        context.read<StockSessionsBloc>().add(
                          const StockSessionsLoadRequested(),
                        );
                        unawaited(
                          context.push(StockCountRoutes.session(sessionId)),
                        );
                      },
                      onOpenComparison: (sessionIdA, sessionIdB) {
                        unawaited(
                          context.push(
                            StockCountRoutes.compare(sessionIdA, sessionIdB),
                          ),
                        );
                      },
                    ),
                    const Expanded(child: _SessionsPhaseBody()),
                  ],
                ),
              );
            },
          ),
    );
  }
}

class _SessionsPhaseBody extends StatelessWidget {
  const _SessionsPhaseBody();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<StockSessionsBloc, StockSessionsState>(
      buildWhen: (prev, curr) {
        if (prev.runtimeType != curr.runtimeType) return true;
        if (prev is StockSessionsFailure && curr is StockSessionsFailure) {
          return prev.message != curr.message;
        }
        return false;
      },
      builder: (context, state) {
        return switch (state) {
          StockSessionsInitial() ||
          StockSessionsLoading() => const StockSessionsSkeletonView(),
          StockSessionsFailure(:final message) => AppErrorView(
            title: l10n.stockCountTitle,
            message: message,
            retryLabel: l10n.commonRetry,
            onRetry: () => context.read<StockSessionsBloc>().add(
              const StockSessionsLoadRequested(),
            ),
          ),
          StockSessionsLoaded() => const _SessionsLoadedContent(),
        };
      },
    );
  }
}

class _SessionsLoadedContent extends StatefulWidget {
  const _SessionsLoadedContent();

  @override
  State<_SessionsLoadedContent> createState() => _SessionsLoadedContentState();
}

class _SessionsLoadedContentState extends State<_SessionsLoadedContent> {
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _collapseSearchNotifier = ValueNotifier<int>(0);
  String? _selectedDetailSessionId;

  @override
  void initState() {
    super.initState();
    final state = context.read<StockSessionsBloc>().state;
    if (state is StockSessionsLoaded && state.searchQuery.isNotEmpty) {
      _searchCtrl.text = state.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _collapseSearchNotifier.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchCtrl.clear();
    context.read<StockSessionsBloc>().add(const StockSessionsResetFilters());
  }

  Future<void> _openCreateSheet(BuildContext context) async {
    final l10n = context.l10n;
    final result =
        await showModalBottomSheet<({String title, String warehouse})>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (sheetCtx) {
            return _SessionFormBottomSheet(
              sheetTitle: l10n.stockCountNewSession,
              confirmLabel: l10n.stockCountNewSession,
              titleLabel: l10n.stockCountSessionTitle,
              warehouseLabel: l10n.stockCountWarehouse,
              cancelLabel: l10n.commonCancel,
              titleRequiredError: l10n.stockCountSessionTitleRequired,
              warehouseRequiredError: l10n.stockCountWarehouseRequired,
            );
          },
        );
    if (result != null && context.mounted) {
      context.read<StockSessionsBloc>().add(
        StockSessionCreated(
          title: result.title,
          warehouseName: result.warehouse,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return BlocListener<StockSessionsBloc, StockSessionsState>(
      listenWhen: (prev, curr) {
        if (curr is! StockSessionsLoaded) return false;
        final prevQuery = prev is StockSessionsLoaded ? prev.searchQuery : '';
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
        builder: (context, paneConstraints) {
          final isWide = paneConstraints.maxWidth >= 700;

          final masterPane = Column(
            children: [
              BlocSelector<
                StockSessionsBloc,
                StockSessionsState,
                _SessionsFilterBarSlice?
              >(
                selector: (state) {
                  if (state is! StockSessionsLoaded) return null;
                  return (
                    searchQuery: state.searchQuery,
                    filter: state.filter,
                    sort: state.sort,
                    totalCount: state.sessions.length,
                    activeCount: state.activeCount,
                    completedCount: state.completedCount,
                    visibleCount: state.visibleSessions.length,
                  );
                },
                builder: (context, vm) {
                  if (vm == null) return const SizedBox.shrink();
                  return StockSearchFilterBar<
                    StockSessionsFilter,
                    StockSessionsSort
                  >(
                    searchController: _searchCtrl,
                    searchFocusNode: _searchFocusNode,
                    searchHint: l10n.stockCountSearchHint,
                    collapsibleSearch: true,
                    collapseSearchListenable: _collapseSearchNotifier,
                    onSearchChanged: (value) =>
                        context.read<StockSessionsBloc>().add(
                          StockSessionsSearchChanged(value),
                        ),
                    onSearchClear: () {
                      _searchCtrl.clear();
                      context.read<StockSessionsBloc>().add(
                        const StockSessionsSearchChanged(''),
                      );
                    },
                    filters: [
                      StockFilterChipItem(
                        value: StockSessionsFilter.all,
                        label: l10n.stockCountFilterAll,
                        count: vm.totalCount,
                      ),
                      StockFilterChipItem(
                        value: StockSessionsFilter.active,
                        label: l10n.stockCountActiveSessions,
                        count: vm.activeCount,
                        accentColor: context.colorScheme.primary,
                      ),
                      StockFilterChipItem(
                        value: StockSessionsFilter.completed,
                        label: l10n.stockCountFilterCompleted,
                        count: vm.completedCount,
                        accentColor: context.semanticColors.success,
                      ),
                    ],
                    selectedFilter: vm.filter,
                    defaultFilter: StockSessionsFilter.all,
                    onFilterChanged: (f) =>
                        context.read<StockSessionsBloc>().add(
                          StockSessionsFilterChanged(f),
                        ),
                    sortOptions: [
                      StockSortOption(
                        value: StockSessionsSort.recentFirst,
                        label: l10n.stockCountSortRecent,
                        icon: FontAwesomeIcons.clock,
                      ),
                      StockSortOption(
                        value: StockSessionsSort.titleAsc,
                        label: l10n.stockCountSortNameAsc,
                        icon: FontAwesomeIcons.arrowDownAZ,
                      ),
                      StockSortOption(
                        value: StockSessionsSort.progressDesc,
                        label: l10n.stockCountSortProgressDesc,
                        icon: FontAwesomeIcons.chartLine,
                      ),
                      StockSortOption(
                        value: StockSessionsSort.discrepanciesDesc,
                        label: l10n.stockCountSortVarianceDesc,
                        icon: FontAwesomeIcons.triangleExclamation,
                      ),
                    ],
                    selectedSort: vm.sort,
                    defaultSort: StockSessionsSort.recentFirst,
                    onSortChanged: (s) => context.read<StockSessionsBloc>().add(
                      StockSessionsSortChanged(s),
                    ),
                    resultsCountText: l10n.stockCountResultsCount(
                      vm.visibleCount,
                    ),
                    onResetAll: _resetFilters,
                  );
                },
              ),
              Expanded(
                child:
                    BlocSelector<
                      StockSessionsBloc,
                      StockSessionsState,
                      _SessionsListSlice?
                    >(
                      selector: (state) {
                        if (state is! StockSessionsLoaded) return null;
                        return (
                          sessions: state.sessions,
                          visibleSessions: state.visibleSessions,
                          selectedSessionIds: state.selectedSessionIds,
                          isSelectionMode: state.isSelectionMode,
                          isQuerying: state.isQuerying,
                        );
                      },
                      builder: (context, vm) {
                        if (vm == null) return const SizedBox.shrink();

                        if (vm.isQuerying) {
                          return const StockSessionsSkeletonList();
                        }

                        if (vm.sessions.isEmpty) {
                          return AppEmptyView(
                            icon: FontAwesomeIcons.boxesStacked,
                            title: l10n.stockCountEmptySessions,
                            message: l10n.stockCountEmptySessionsHint,
                            action: AppButton(
                              label: l10n.stockCountNewSession,
                              onPressed: () => _openCreateSheet(context),
                            ),
                          );
                        }

                        if (vm.visibleSessions.isEmpty) {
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

                        final activeSessions = vm.visibleSessions
                            .where((s) => !s.isCompleted)
                            .toList(growable: false);
                        final completedSessions = vm.visibleSessions
                            .where((s) => s.isCompleted)
                            .toList(growable: false);

                        return RefreshIndicator(
                          onRefresh: () {
                            final completer = Completer<void>();
                            context.read<StockSessionsBloc>().add(
                              StockSessionsLoadRequested(completer: completer),
                            );
                            return completer.future;
                          },
                          child: AppSlidableAutoCloseGroup(
                            child: CustomScrollView(
                              slivers: [
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.lg,
                                    AppSpacing.sm,
                                    AppSpacing.lg,
                                    0,
                                  ),
                                  sliver: SliverMainAxisGroup(
                                    slivers: [
                                      if (activeSessions.isNotEmpty) ...[
                                        SliverToBoxAdapter(
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: AppSpacing.xs,
                                            ),
                                            child: AppSectionHeader(
                                              title:
                                                  '${l10n.stockCountActiveSessions} (${activeSessions.length})',
                                            ),
                                          ),
                                        ),
                                        SliverList.builder(
                                          itemCount: activeSessions.length,
                                          itemBuilder: (context, index) =>
                                              _buildSessionRow(
                                                context,
                                                activeSessions[index],
                                                isWide: isWide,
                                                isSelectionMode:
                                                    vm.isSelectionMode,
                                                isSelected: vm
                                                    .selectedSessionIds
                                                    .contains(
                                                      activeSessions[index].id,
                                                    ),
                                              ),
                                        ),
                                        const SliverToBoxAdapter(
                                          child: SizedBox(
                                            height: AppSpacing.md,
                                          ),
                                        ),
                                      ],
                                      if (completedSessions.isNotEmpty) ...[
                                        SliverToBoxAdapter(
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: AppSpacing.xs,
                                            ),
                                            child: AppSectionHeader(
                                              title:
                                                  '${l10n.stockCountCompletedSessions} (${completedSessions.length})',
                                            ),
                                          ),
                                        ),
                                        SliverList.builder(
                                          itemCount: completedSessions.length,
                                          itemBuilder: (context, index) =>
                                              _buildSessionRow(
                                                context,
                                                completedSessions[index],
                                                isWide: isWide,
                                                isSelectionMode:
                                                    vm.isSelectionMode,
                                                isSelected: vm
                                                    .selectedSessionIds
                                                    .contains(
                                                      completedSessions[index]
                                                          .id,
                                                    ),
                                              ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SliverPadding(
                                  padding: EdgeInsets.only(
                                    bottom: AppSpacing.xxxl * 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
              ),
            ],
          );

          return BlocSelector<StockSessionsBloc, StockSessionsState, bool>(
            selector: (state) {
              if (state is! StockSessionsLoaded ||
                  _selectedDetailSessionId == null) {
                return false;
              }
              return state.sessions.any(
                (s) => s.id == _selectedDetailSessionId,
              );
            },
            builder: (context, detailExists) {
              final activeDetailId = detailExists
                  ? _selectedDetailSessionId
                  : null;
              return AppListDetailPane(
                twoPaneMinWidth: 700,
                master: masterPane,
                detail: activeDetailId == null
                    ? null
                    : StockCountSessionScreen(
                        key: ValueKey(activeDetailId),
                        sessionId: activeDetailId,
                        embeddedMode: true,
                        onSessionMutated: () {
                          if (context.mounted) {
                            context.read<StockSessionsBloc>().add(
                              const StockSessionsLoadRequested(),
                            );
                          }
                        },
                      ),
                placeholder: AppEmptyView(
                  icon: FontAwesomeIcons.clipboardList,
                  title: l10n.stockCountTitle,
                  message: l10n.stockCountSubtitle,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSessionRow(
    BuildContext context,
    StockCountSession session, {
    required bool isWide,
    required bool isSelectionMode,
    required bool isSelected,
  }) {
    final l10n = context.l10n;

    return RepaintBoundary(
      key: ValueKey(session.id),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: AppSlidable(
          groupTag: 'stock_sessions',
          enabled: !isSelectionMode,
          endActions: [
            AppSlidableAction.delete(
              label: l10n.commonDelete,
              onPressed: (_) {
                context.read<StockSessionsBloc>().add(
                  StockSessionDeleted(session.id),
                );
              },
            ),
          ],
          child: _SessionTile(
            session: session,
            isSelectionMode: isSelectionMode,
            isSelected: isSelected,
            isActiveDetail: isWide && _selectedDetailSessionId == session.id,
            onTap: () async {
              if (isSelectionMode) {
                unawaited(HapticFeedback.selectionClick());
                context.read<StockSessionsBloc>().add(
                  StockSessionSelectionToggled(session.id),
                );
                return;
              }
              if (isWide) {
                setState(() => _selectedDetailSessionId = session.id);
                return;
              }
              await context.push<void>(StockCountRoutes.session(session.id));
              if (context.mounted) {
                context.read<StockSessionsBloc>().add(
                  const StockSessionsLoadRequested(),
                );
              }
            },
            onLongPress: () {
              HapticFeedback.mediumImpact();
              context.read<StockSessionsBloc>().add(
                StockSessionSelectionToggled(session.id),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.session,
    required this.isSelectionMode,
    required this.isSelected,
    required this.isActiveDetail,
    required this.onTap,
    required this.onLongPress,
  });

  final StockCountSession session;
  final bool isSelectionMode;
  final bool isSelected;
  final bool isActiveDetail;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final semantic = context.semanticColors;
    final l10n = context.l10n;
    final displayTotal = session.visibleTotalItems;
    final progress = displayTotal == 0
        ? 0.0
        : (session.countedItems / displayTotal).clamp(0.0, 1.0);
    final statusColor = session.isCompleted
        ? semantic.success
        : session.status == StockCountStatus.inProgress
        ? scheme.primary
        : scheme.outline;

    return GestureDetector(
      onLongPress: onLongPress,
      child: AppCard(
        onTap: onTap,
        color: isSelected || isActiveDetail
            ? scheme.primaryContainer.withValues(alpha: 0.28)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isSelectionMode) ...[
                  Checkbox(
                    value: isSelected,
                    onChanged: (_) => onTap(),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ] else ...[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    alignment: Alignment.center,
                    child: FaIcon(
                      session.isCompleted
                          ? FontAwesomeIcons.circleCheck
                          : FontAwesomeIcons.clipboardList,
                      size: AppIconSize.md,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.title,
                        style: context.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        session.warehouseName,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  flex: 0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 132),
                    child: StockStatusBadge(
                      label: session.isCompleted
                          ? l10n.stockCountStatusCompleted
                          : session.status == StockCountStatus.inProgress
                          ? l10n.stockCountStatusInProgress
                          : l10n.stockCountStatusDraft,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            StockProgressBar(value: progress, color: statusColor),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '${session.countedItems}/$displayTotal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (session.discrepancyItems > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      '${l10n.stockCountFilterVariance}: ${session.discrepancyItems}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: context.textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: semantic.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ContextualSelectionBar extends StatelessWidget {
  const _ContextualSelectionBar({
    required this.selectedCount,
    required this.onCompare,
    required this.onMerge,
    required this.onClear,
  });

  final int selectedCount;
  final VoidCallback? onCompare;
  final VoidCallback? onMerge;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stackButtons =
                  constraints.maxWidth < 300 || textScale > 1.35;

              final compareButton = AppButton(
                label: l10n.stockCountCompareSessions,
                icon: FontAwesomeIcons.codeCompare,
                variant: AppButtonVariant.outlined,
                size: AppButtonSize.small,
                expand: true,
                onPressed: onCompare,
              );

              final mergeButton = AppButton(
                label: l10n.stockCountMergeSessions,
                icon: FontAwesomeIcons.objectGroup,
                size: AppButtonSize.small,
                expand: true,
                onPressed: onMerge,
              );

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          l10n.stockCountSelectedCount(selectedCount),
                          style: context.textTheme.labelMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: onClear,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: scheme.onSurfaceVariant,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                        ),
                        icon: const FaIcon(
                          FontAwesomeIcons.xmark,
                          size: AppIconSize.xs,
                        ),
                        label: Text(l10n.commonCancel),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (stackButtons) ...[
                    compareButton,
                    const SizedBox(height: AppSpacing.xs),
                    mergeButton,
                  ] else
                    Row(
                      children: [
                        Expanded(child: compareButton),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: mergeButton),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SessionFormBottomSheet extends StatefulWidget {
  const _SessionFormBottomSheet({
    required this.sheetTitle,
    required this.confirmLabel,
    required this.titleLabel,
    required this.warehouseLabel,
    required this.cancelLabel,
    required this.titleRequiredError,
    required this.warehouseRequiredError,
    this.initialTitle = '',
    this.initialWarehouse = '',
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
  State<_SessionFormBottomSheet> createState() =>
      _SessionFormBottomSheetState();
}

class _SessionFormBottomSheetState extends State<_SessionFormBottomSheet> {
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
            Text(
              widget.sheetTitle,
              style: context.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _titleCtrl,
              label: widget.titleLabel,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? widget.titleRequiredError
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _warehouseCtrl,
              label: widget.warehouseLabel,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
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
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: widget.confirmLabel,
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
