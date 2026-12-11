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
import '../../locator.dart';
import '../bloc/stock_sessions/stock_sessions_bloc.dart';
import '../bloc/stock_sessions/stock_sessions_event.dart';
import '../bloc/stock_sessions/stock_sessions_state.dart';
import '../stock_count_routes.dart';
import '../widgets/stock_bottom_dock.dart';
import '../widgets/stock_progress_bar.dart';
import '../widgets/stock_status_badge.dart';
import 'stock_count_session_screen.dart';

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
  final _searchCtrl = TextEditingController();
  String? _selectedDetailSessionId;
  int _lastHandledEffectId = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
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

  Future<void> _openMergeSheet(
    BuildContext context,
    StockSessionsLoaded state,
  ) async {
    final l10n = context.l10n;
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
          initialTitle: initialTitle,
          initialWarehouse: initialWarehouse,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return BlocConsumer<StockSessionsBloc, StockSessionsState>(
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
      builder: (context, state) {
        final loaded = state is StockSessionsLoaded ? state : null;
        final isSelectionMode = loaded?.isSelectionMode ?? false;
        final syncSubtitle = loaded == null
            ? null
            : switch (loaded.syncStatus) {
                SyncStatus.syncing => l10n.stockCountSyncing,
                SyncStatus.error => l10n.stockCountSyncError,
                SyncStatus.idle => l10n.stockCountSyncedLabel,
              };

        return AppScaffold(
          title: isSelectionMode
              ? l10n.stockCountSelectedCount(loaded!.selectedSessionIds.length)
              : l10n.stockCountTitle,
          subtitle: isSelectionMode ? null : syncSubtitle,
          padding: EdgeInsets.zero,
          actions: [
            if (loaded != null && loaded.isSyncing)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: AppLoading(size: AppIconSize.md),
              )
            else
              IconButton(
                tooltip: l10n.stockCountSyncing,
                icon: const FaIcon(
                  FontAwesomeIcons.arrowsRotate,
                  size: AppIconSize.md,
                ),
                onPressed: () => context.read<StockSessionsBloc>().add(
                  const StockSessionsSyncRequested(),
                ),
              ),
            IconButton(
              tooltip: isSelectionMode
                  ? l10n.commonCancel
                  : l10n.stockCountMergeSessions,
              icon: FaIcon(
                isSelectionMode
                    ? FontAwesomeIcons.xmark
                    : FontAwesomeIcons.listCheck,
                size: AppIconSize.md,
              ),
              onPressed: () {
                final bloc = context.read<StockSessionsBloc>();
                if (isSelectionMode) {
                  bloc.add(const StockSessionSelectionCleared());
                } else if (loaded != null && loaded.visibleSessions.isNotEmpty) {
                  bloc.add(
                    StockSessionSelectionToggled(
                      loaded.visibleSessions.first.id,
                    ),
                  );
                }
              },
            ),
          ],
          floatingActionButton: isSelectionMode
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openCreateSheet(context),
                  icon: const FaIcon(
                    FontAwesomeIcons.plus,
                    size: AppIconSize.md,
                  ),
                  label: Text(l10n.stockCountNewSession),
                ),
          bottomNavigationBar: isSelectionMode && loaded != null
              ? _ContextualSelectionBar(
                  selectedCount: loaded.selectedSessionIds.length,
                  onCompare: loaded.selectedSessionIds.length == 2
                      ? () {
                          final ids = loaded.selectedSessionIds.toList();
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
                  onMerge: loaded.selectedSessionIds.length >= 2
                      ? () => _openMergeSheet(context, loaded)
                      : null,
                  onClear: () => context.read<StockSessionsBloc>().add(
                    const StockSessionSelectionCleared(),
                  ),
                )
              : null,
          body: _buildBody(context, state),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, StockSessionsState state) {
    final l10n = context.l10n;
    switch (state) {
      case StockSessionsInitial():
      case StockSessionsLoading():
        return const AppSkeletonList(hasLeading: true);
      case StockSessionsFailure(:final message):
        return AppErrorView(
          title: l10n.stockCountTitle,
          message: message,
          retryLabel: l10n.commonRetry,
          onRetry: () => context.read<StockSessionsBloc>().add(
            const StockSessionsLoadRequested(),
          ),
        );
      case StockSessionsLoaded():
        final visible = state.visibleSessions;
        final activeSessions = visible
            .where((s) => !s.isCompleted)
            .toList(growable: false);
        final completedSessions = visible
            .where((s) => s.isCompleted)
            .toList(growable: false);

        if (_selectedDetailSessionId != null &&
            !state.sessions.any((s) => s.id == _selectedDetailSessionId)) {
          _selectedDetailSessionId = null;
        }

        final masterPane = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: AppSearchField(
                controller: _searchCtrl,
                hint: l10n.stockCountSearchHint,
                onChanged: (value) => context.read<StockSessionsBloc>().add(
                  StockSessionsSearchChanged(value),
                ),
                onClear: () {
                  _searchCtrl.clear();
                  context.read<StockSessionsBloc>().add(
                    const StockSessionsSearchChanged(''),
                  );
                },
              ),
            ),
            _FolderFilterBar(
              selected: state.filter,
              allCount: state.sessions.length,
              activeCount: state.sessions.where((s) => !s.isCompleted).length,
              completedCount: state.sessions.where((s) => s.isCompleted).length,
              onChanged: (f) => context.read<StockSessionsBloc>().add(
                StockSessionsFilterChanged(f),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? AppEmptyView(
                      icon: FontAwesomeIcons.boxesStacked,
                      title: l10n.stockCountEmptySessions,
                      message: l10n.stockCountEmptySessionsHint,
                      action: AppButton(
                        label: l10n.stockCountNewSession,
                        onPressed: () => _openCreateSheet(context),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async {
                        context.read<StockSessionsBloc>().add(
                          const StockSessionsLoadRequested(),
                        );
                      },
                      child: AppSlidableAutoCloseGroup(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.xxxl * 2,
                          ),
                          children: [
                            if (activeSessions.isNotEmpty) ...[
                              AppSectionHeader(
                                title:
                                    '${l10n.stockCountActiveSessions} (${activeSessions.length})',
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              for (final session in activeSessions)
                                _buildSessionRow(context, state, session),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (completedSessions.isNotEmpty) ...[
                              AppSectionHeader(
                                title:
                                    '${l10n.stockCountCompletedSessions} (${completedSessions.length})',
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              for (final session in completedSessions)
                                _buildSessionRow(context, state, session),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );

        return AppListDetailPane(
          master: masterPane,
          detail: _selectedDetailSessionId == null
              ? null
              : StockCountSessionScreen(
                  key: ValueKey(_selectedDetailSessionId),
                  sessionId: _selectedDetailSessionId!,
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
    }
  }

  Widget _buildSessionRow(
    BuildContext context,
    StockSessionsLoaded state,
    StockCountSession session,
  ) {
    final l10n = context.l10n;
    final isSelected = state.selectedSessionIds.contains(session.id);
    final isWide = MediaQuery.sizeOf(context).width >= 700;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppSlidable(
        groupTag: 'stock_sessions',
        enabled: !state.isSelectionMode,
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
          isSelectionMode: state.isSelectionMode,
          isSelected: isSelected,
          isActiveDetail: isWide && _selectedDetailSessionId == session.id,
          onTap: () async {
            if (state.isSelectionMode) {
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
    );
  }
}

class _FolderFilterBar extends StatelessWidget {
  const _FolderFilterBar({
    required this.selected,
    required this.allCount,
    required this.activeCount,
    required this.completedCount,
    required this.onChanged,
  });

  final StockSessionsFilter selected;
  final int allCount;
  final int activeCount;
  final int completedCount;
  final ValueChanged<StockSessionsFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final items = [
      (StockSessionsFilter.all, l10n.stockCountFilterAll, allCount),
      (StockSessionsFilter.active, l10n.stockCountActiveSessions, activeCount),
      (
        StockSessionsFilter.completed,
        l10n.stockCountFilterCompleted,
        completedCount,
      ),
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final (filter, label, count) = items[index];
          final active = selected == filter;
          return FilterChip(
            selected: active,
            showCheckmark: false,
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '$count',
                  style: context.textTheme.labelSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: active
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            onSelected: (_) {
              HapticFeedback.selectionClick();
              onChanged(filter);
            },
          );
        },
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
    final progress = session.totalItems == 0
        ? 0.0
        : session.countedItems / session.totalItems;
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
              StockStatusBadge(
                label: session.isCompleted
                    ? l10n.stockCountStatusCompleted
                    : session.status == StockCountStatus.inProgress
                    ? l10n.stockCountStatusInProgress
                    : l10n.stockCountStatusDraft,
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          StockProgressBar(value: progress, color: statusColor),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Text(
                '${session.countedItems}/${session.totalItems}',
                style: context.textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (session.discrepancyItems > 0)
                Text(
                  '${l10n.stockCountFilterVariance}: ${session.discrepancyItems}',
                  style: context.textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: semantic.warning,
                    fontWeight: FontWeight.w600,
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
    return StockBottomDock(
      child: Row(
        children: [
          Expanded(
            child: AppButton(
              label: l10n.stockCountCompareSessions,
              icon: FontAwesomeIcons.codeCompare,
              variant: AppButtonVariant.outlined,
              onPressed: onCompare,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: AppButton(
              label: l10n.stockCountMergeSessions,
              icon: FontAwesomeIcons.objectGroup,
              onPressed: onMerge,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          IconButton(
            tooltip: l10n.commonCancel,
            onPressed: onClear,
            icon: const FaIcon(
              FontAwesomeIcons.xmark,
              size: AppIconSize.md,
            ),
          ),
        ],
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
    this.initialTitle = '',
    this.initialWarehouse = '',
  });

  final String sheetTitle;
  final String confirmLabel;
  final String titleLabel;
  final String warehouseLabel;
  final String cancelLabel;
  final String initialTitle;
  final String initialWarehouse;

  @override
  State<_SessionFormBottomSheet> createState() =>
      _SessionFormBottomSheetState();
}

class _SessionFormBottomSheetState extends State<_SessionFormBottomSheet> {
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
    final title = _titleCtrl.text.trim();
    final warehouse = _warehouseCtrl.text.trim();
    if (title.isEmpty || warehouse.isEmpty) return;
    Navigator.of(context).pop((title: title, warehouse: warehouse));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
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
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _warehouseCtrl,
            label: widget.warehouseLabel,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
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
    );
  }
}
