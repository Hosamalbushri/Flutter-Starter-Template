import 'package:app_ui/app_ui.dart';
import 'package:architecture/architecture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_session.dart';
import '../../domain/usecases/merge_stock_sessions.dart';
import '../../locator.dart';
import '../bloc/stock_sessions/stock_sessions_bloc.dart';
import '../bloc/stock_sessions/stock_sessions_event.dart';
import '../bloc/stock_sessions/stock_sessions_state.dart';
import '../stock_count_routes.dart';

class StockSessionsListScreen extends StatelessWidget {
  const StockSessionsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<StockSessionsBloc>()..add(const StockSessionsLoadRequested()),
      child: const _StockSessionsView(),
    );
  }
}

class _StockSessionsView extends StatefulWidget {
  const _StockSessionsView();

  @override
  State<_StockSessionsView> createState() => _StockSessionsViewState();
}

class _StockSessionsViewState extends State<_StockSessionsView> {
  bool _selectionMode = false;
  final List<String> _selectedIds = [];

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      _selectedIds.clear();
    });
  }

  void _toggleItem(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _mergeSelected(
    BuildContext context,
    List<StockCountSession> allSessions,
  ) async {
    final l10n = context.l10n;
    final first = allSessions
        .where((s) => s.id == _selectedIds.first)
        .firstOrNull;
    final input = await showDialog<({String title, String warehouse})>(
      context: context,
      builder: (_) => _CreateSessionDialog(
        dialogTitle: l10n.stockCountMergeSessions,
        initialTitle:
            '${l10n.stockCountMergeSessions} (${_selectedIds.length})',
        initialWarehouse: first?.warehouseName ?? '',
      ),
    );
    if (input == null || !context.mounted) return;

    final res = await getIt<MergeStockSessionsUseCase>()(
      MergeStockSessionsParams(
        sessionIds: List<String>.of(_selectedIds),
        title: input.title,
        warehouseName: input.warehouse,
      ),
    );
    if (!context.mounted) return;

    switch (res) {
      case Ok(value: final merged):
        setState(() {
          _selectionMode = false;
          _selectedIds.clear();
        });
        AppSnackbar.show(
          context,
          message: l10n.stockCountMergedSuccess(
            merged.sourceSessionCount,
            merged.overlappingItemsCount,
          ),
          variant: AppSnackbarVariant.success,
        );
        context.read<StockSessionsBloc>().add(
          const StockSessionsLoadRequested(),
        );
        await context.push(StockCountRoutes.session(merged.mergedSession.id));
      case Err(:final failure):
        AppSnackbar.show(
          context,
          message: failure.message,
          variant: AppSnackbarVariant.error,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.stockCountTitle,
      padding: EdgeInsets.zero,
      actions: [
        if (_selectionMode && _selectedIds.length == 2)
          IconButton(
            tooltip: l10n.stockCountCompareSessions,
            icon: const Icon(Icons.compare_arrows_rounded),
            onPressed: () {
              final a = _selectedIds[0];
              final b = _selectedIds[1];
              setState(() {
                _selectionMode = false;
                _selectedIds.clear();
              });
              context.push(StockCountRoutes.compare(a, b));
            },
          ),
        if (_selectionMode && _selectedIds.length >= 2)
          BlocBuilder<StockSessionsBloc, StockSessionsState>(
            builder: (context, state) {
              final sessions = state is StockSessionsLoaded
                  ? state.sessions
                  : const <StockCountSession>[];
              return IconButton(
                tooltip: l10n.stockCountMergeSessions,
                icon: const Icon(Icons.merge_type_rounded),
                onPressed: () => _mergeSelected(context, sessions),
              );
            },
          ),
        IconButton(
          tooltip: l10n.stockCountSelectTwoSessions,
          icon: Icon(
            _selectionMode ? Icons.close : Icons.checklist_rounded,
          ),
          onPressed: _toggleSelectionMode,
        ),
        if (!_selectionMode)
          BlocBuilder<StockSessionsBloc, StockSessionsState>(
            builder: (context, state) {
              final isSyncing = state is StockSessionsLoaded && state.isSyncing;
              return IconButton(
                onPressed: isSyncing
                    ? null
                    : () => context.read<StockSessionsBloc>().add(
                        const StockSessionsSyncRequested(),
                      ),
                icon: isSyncing
                    ? const SizedBox(
                        width: AppIconSize.md,
                        height: AppIconSize.md,
                        child: CircularProgressIndicator(
                          strokeWidth: AppBorderWidth.progress,
                        ),
                      )
                    : const Icon(Icons.sync),
              );
            },
          ),
      ],
      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showCreateSessionDialog(context),
              icon: const Icon(Icons.add),
              label: Text(l10n.stockCountNewSession),
            ),
      body: BlocConsumer<StockSessionsBloc, StockSessionsState>(
        listener: (context, state) {
          if (state is StockSessionsLoaded && state.errorMessage != null) {
            AppSnackbar.show(
              context,
              message: state.errorMessage!,
              variant: AppSnackbarVariant.error,
            );
          }
        },
        builder: (context, state) => switch (state) {
          StockSessionsInitial() ||
          StockSessionsLoading() => const AppLoading(),
          StockSessionsFailure(:final message) => AppErrorView(
            title: l10n.stockCountTitle,
            message: message,
            retryLabel: l10n.commonRetry,
            onRetry: () => context.read<StockSessionsBloc>().add(
              const StockSessionsLoadRequested(),
            ),
          ),
          StockSessionsLoaded(:final sessions) when sessions.isEmpty =>
            AppEmptyView(
              icon: FontAwesomeIcons.boxesStacked,
              title: l10n.stockCountEmptySessions,
              message: l10n.stockCountEmptySessionsHint,
              action: FilledButton.icon(
                onPressed: () => _showCreateSessionDialog(context),
                icon: const Icon(Icons.add),
                label: Text(l10n.stockCountNewSession),
              ),
            ),
          StockSessionsLoaded(:final sessions) => RefreshIndicator(
            onRefresh: () async {
              context.read<StockSessionsBloc>().add(
                const StockSessionsLoadRequested(),
              );
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                96,
              ),
              itemCount: sessions.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _SessionsKpiStrip(sessions: sessions),
                  );
                }
                final session = sessions[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _SessionCard(
                    key: ValueKey(session.id),
                    session: session,
                    isSelectionMode: _selectionMode,
                    isSelected: _selectedIds.contains(session.id),
                    onTap: () async {
                      if (_selectionMode) {
                        _toggleItem(session.id);
                        return;
                      }
                      await context.push(StockCountRoutes.session(session.id));
                      if (context.mounted) {
                        context.read<StockSessionsBloc>().add(
                          const StockSessionsLoadRequested(),
                        );
                      }
                    },
                    onDelete: () async {
                      final confirmed = await AppConfirmDialog.show(
                        context,
                        title: l10n.commonDelete,
                        message: l10n.stockCountDeleteSessionConfirm,
                        confirmLabel: l10n.commonDelete,
                        cancelLabel: l10n.commonCancel,
                      );
                      if (confirmed && context.mounted) {
                        context.read<StockSessionsBloc>().add(
                          StockSessionDeleted(session.id),
                        );
                      }
                    },
                  ),
                );
              },
            ),
          ),
        },
      ),
    );
  }

  Future<void> _showCreateSessionDialog(BuildContext context) async {
    final input = await showDialog<({String title, String warehouse})>(
      context: context,
      builder: (_) => const _CreateSessionDialog(),
    );

    if (input != null && context.mounted) {
      context.read<StockSessionsBloc>().add(
        StockSessionCreated(
          title: input.title,
          warehouseName: input.warehouse,
        ),
      );
    }
  }
}

class _SessionsKpiStrip extends StatelessWidget {
  const _SessionsKpiStrip({required this.sessions});

  final List<StockCountSession> sessions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = sessions.where((s) => !s.isCompleted).length;
    final completed = sessions.where((s) => s.isCompleted).length;

    return Row(
      children: [
        Expanded(
          child: _KpiBox(
            label: l10n.stockCountTotalItemsLabel,
            value: '${sessions.length}',
            color: scheme.primary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _KpiBox(
            label: l10n.stockCountActiveSessions,
            value: '$active',
            color: scheme.tertiary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _KpiBox(
            label: l10n.stockCountCompletedSessions,
            value: '$completed',
            color: context.semanticColors.success,
          ),
        ),
      ],
    );
  }
}

class _KpiBox extends StatelessWidget {
  const _KpiBox({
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
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateSessionDialog extends StatefulWidget {
  const _CreateSessionDialog({
    this.dialogTitle,
    this.initialTitle = '',
    this.initialWarehouse = '',
  });

  final String? dialogTitle;
  final String initialTitle;
  final String initialWarehouse;

  @override
  State<_CreateSessionDialog> createState() => _CreateSessionDialogState();
}

class _CreateSessionDialogState extends State<_CreateSessionDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _warehouseCtrl;
  final _formKey = GlobalKey<FormState>();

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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.dialogTitle ?? l10n.stockCountNewSession),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: _titleCtrl,
              label: l10n.stockCountSessionTitle,
              hint: l10n.stockCountSessionTitleHint,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.stockCountSessionTitleRequired
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _warehouseCtrl,
              label: l10n.stockCountWarehouse,
              hint: l10n.stockCountWarehouseHint,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.stockCountWarehouseRequired
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                title: _titleCtrl.text.trim(),
                warehouse: _warehouseCtrl.text.trim(),
              ));
            }
          },
          child: Text(l10n.stockCountCreateAction),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    super.key,
    required this.session,
    required this.onTap,
    required this.onDelete,
    this.isSelectionMode = false,
    this.isSelected = false,
  });

  final StockCountSession session;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool isSelectionMode;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusLabel = switch (session.status) {
      StockCountStatus.draft => l10n.stockCountStatusDraft,
      StockCountStatus.inProgress => l10n.stockCountStatusInProgress,
      StockCountStatus.completed => l10n.stockCountStatusCompleted,
    };
    final statusColor = switch (session.status) {
      StockCountStatus.draft => scheme.outline,
      StockCountStatus.inProgress => scheme.primary,
      StockCountStatus.completed => context.semanticColors.success,
    };

    final progress = session.totalItems == 0
        ? 0.0
        : (session.countedItems / session.totalItems).clamp(0.0, 1.0);
    final pct = (progress * 100).round();

    return AppCard(
      onTap: onTap,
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
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(
                          Icons.warehouse_outlined,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            session.warehouseName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  statusLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onDelete,
                tooltip: l10n.commonDelete,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Text(
                '${l10n.stockCountProgressLabel}: $pct%',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                '${session.countedItems} / ${session.totalItems}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: scheme.surfaceContainerHighest,
              color: statusColor,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _StatPill(
                label: l10n.stockCountTotalItemsLabel,
                value: '${session.totalItems}',
              ),
              _StatPill(
                label: l10n.stockCountMatchedLabel,
                value: '${session.matchedItems}',
                color: context.semanticColors.success,
              ),
              _StatPill(
                label: l10n.stockCountDiscrepancyLabel,
                value: '${session.discrepancyItems}',
                color: session.discrepancyItems > 0 ? scheme.error : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: (color ?? theme.colorScheme.surfaceContainerHighest).withValues(
          alpha: color != null ? 0.12 : 1.0,
        ),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        '$label: $value',
        style: theme.textTheme.labelSmall?.copyWith(
          color: color ?? theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
