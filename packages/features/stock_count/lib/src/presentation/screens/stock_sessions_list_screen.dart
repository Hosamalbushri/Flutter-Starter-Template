import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_session.dart';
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

class _StockSessionsView extends StatelessWidget {
  const _StockSessionsView();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.stockCountTitle,
      padding: EdgeInsets.zero,
      actions: [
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
      floatingActionButton: FloatingActionButton.extended(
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
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                96,
              ),
              itemCount: sessions.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final session = sessions[index];
                return _SessionCard(
                  session: session,
                  onTap: () async {
                    await context.push(StockCountRoutes.session(session.id));
                    if (context.mounted) {
                      context.read<StockSessionsBloc>().add(
                        const StockSessionsLoadRequested(),
                      );
                    }
                  },
                  onDelete: () => context.read<StockSessionsBloc>().add(
                    StockSessionDeleted(session.id),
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

class _CreateSessionDialog extends StatefulWidget {
  const _CreateSessionDialog();

  @override
  State<_CreateSessionDialog> createState() => _CreateSessionDialogState();
}

class _CreateSessionDialogState extends State<_CreateSessionDialog> {
  final _titleCtrl = TextEditingController();
  final _warehouseCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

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
      title: Text(l10n.stockCountNewSession),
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
    required this.session,
    required this.onTap,
    required this.onDelete,
  });

  final StockCountSession session;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final statusLabel = switch (session.status) {
      StockCountStatus.draft => l10n.stockCountStatusDraft,
      StockCountStatus.inProgress => l10n.stockCountStatusInProgress,
      StockCountStatus.completed => l10n.stockCountStatusCompleted,
    };
    final statusColor = switch (session.status) {
      StockCountStatus.draft => theme.colorScheme.outline,
      StockCountStatus.inProgress => theme.colorScheme.primary,
      StockCountStatus.completed => theme.colorScheme.tertiary,
    };

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  session.title,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Chip(
                label: Text(statusLabel),
                side: BorderSide(color: statusColor),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
                tooltip: l10n.commonDelete,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            session.warehouseName,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _StatPill(
                label: l10n.stockCountTotalItemsLabel,
                value: '${session.totalItems}',
              ),
              const SizedBox(width: AppSpacing.md),
              _StatPill(
                label: l10n.stockCountMatchedLabel,
                value: '${session.matchedItems}',
              ),
              const SizedBox(width: AppSpacing.md),
              _StatPill(
                label: l10n.stockCountDiscrepancyLabel,
                value: '${session.discrepancyItems}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text('$label: $value', style: theme.textTheme.labelMedium),
    );
  }
}
