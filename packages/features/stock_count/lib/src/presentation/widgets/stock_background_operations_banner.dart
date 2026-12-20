import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_merge_compare.dart';
import '../services/stock_operation_task_manager.dart';

/// Live background operations banner shown in `StockSessionsListScreen` for
/// active, completed, or failed merge and comparison tasks so users can leave,
/// monitor status, and return directly to the result.
class StockBackgroundOperationsBanner extends StatelessWidget {
  const StockBackgroundOperationsBanner({
    super.key,
    required this.onOpenMergedSession,
    required this.onOpenComparison,
  });

  final ValueChanged<String> onOpenMergedSession;
  final void Function(String sessionIdA, String sessionIdB) onOpenComparison;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StockOperationTaskManager.instance,
      builder: (context, _) {
        final manager = StockOperationTaskManager.instance;
        final merges = manager.mergeTasks;
        final comparisons = manager.comparisonTasks;
        final saves = manager.saveSessionTasks;
        if (merges.isEmpty && comparisons.isEmpty && saves.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final task in merges)
              _MergeTaskCard(
                task: task,
                onOpenSession: (sessionId) {
                  manager.clearMergeTask(task.taskKey);
                  onOpenMergedSession(sessionId);
                },
                onDismiss: () => manager.clearMergeTask(task.taskKey),
              ),
            for (final task in saves)
              _SaveSessionTaskCard(
                task: task,
                onOpenSession: (sessionId) {
                  manager.clearSaveTask(task.taskKey);
                  onOpenMergedSession(sessionId);
                },
                onDismiss: () => manager.clearSaveTask(task.taskKey),
              ),
            for (final task in comparisons)
              _ComparisonTaskCard(
                task: task,
                onOpen: () {
                  if (!task.isRunning && task.report != null) {
                    manager.clearComparisonTask(task.taskKey);
                  }
                  onOpenComparison(task.sessionIdA, task.sessionIdB);
                },
                onDismiss: () => manager.clearComparisonTask(task.taskKey),
              ),
          ],
        );
      },
    );
  }
}

class _MergeTaskCard extends StatelessWidget {
  const _MergeTaskCard({
    required this.task,
    required this.onOpenSession,
    required this.onDismiss,
  });

  final StockMergeTask task;
  final ValueChanged<String> onOpenSession;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isError = task.errorMessage != null && !task.isRunning;
    final result = task.result;
    final isDone = !task.isRunning && result != null;
    final title = task.isRunning
        ? l10n.stockCountBackgroundMergeRunning(task.title)
        : isError
        ? l10n.stockCountBackgroundMergeFailed(task.title)
        : l10n.stockCountBackgroundMergeDone(result?.totalMergedItems ?? 0);

    return _OperationBannerCard(
      title: title,
      subtitle: task.isRunning
          ? _phaseSubtitle(l10n, task.progress, isMerge: true)
          : task.errorMessage,
      progressFraction: task.isRunning ? task.progress?.fraction : null,
      isRunning: task.isRunning,
      isDone: isDone,
      isError: isError,
      actionLabel: isDone ? l10n.stockCountBackgroundOpenSession : null,
      onAction: isDone ? () => onOpenSession(result.mergedSession.id) : null,
      onDismiss: task.isRunning ? null : onDismiss,
    );
  }
}

class _SaveSessionTaskCard extends StatelessWidget {
  const _SaveSessionTaskCard({
    required this.task,
    required this.onOpenSession,
    required this.onDismiss,
  });

  final StockSaveSessionTask task;
  final ValueChanged<String> onOpenSession;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isError = task.errorMessage != null && !task.isRunning;
    final session = task.session;
    final isDone = !task.isRunning && session != null;
    final title = task.isRunning
        ? '${l10n.stockCountCreateSessionFromComparison}: ${task.title}'
        : isError
        ? l10n.stockCountBackgroundMergeFailed(task.title)
        : l10n.stockCountSessionCreatedFromComparison(
            session?.title ?? task.title,
          );

    return _OperationBannerCard(
      title: title,
      subtitle: task.isRunning
          ? _phaseSubtitle(l10n, task.progress, isMerge: true)
          : task.errorMessage,
      progressFraction: task.isRunning ? task.progress?.fraction : null,
      isRunning: task.isRunning,
      isDone: isDone,
      isError: isError,
      actionLabel: isDone ? l10n.stockCountBackgroundOpenSession : null,
      onAction: isDone ? () => onOpenSession(session.id) : null,
      onDismiss: task.isRunning ? null : onDismiss,
    );
  }
}

class _ComparisonTaskCard extends StatelessWidget {
  const _ComparisonTaskCard({
    required this.task,
    required this.onOpen,
    required this.onDismiss,
  });

  final StockComparisonTask task;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isError = task.errorMessage != null && !task.isRunning;
    final report = task.report;
    final isDone = !task.isRunning && report != null;
    final title = task.isRunning
        ? l10n.stockCountBackgroundCompareRunning
        : isError
        ? l10n.stockCountBackgroundCompareFailed
        : l10n.stockCountBackgroundCompareDone(report?.totalUniqueItems ?? 0);

    return _OperationBannerCard(
      title: title,
      subtitle: task.isRunning
          ? _phaseSubtitle(l10n, task.progress, isMerge: false)
          : task.errorMessage,
      progressFraction: task.isRunning ? task.progress?.fraction : null,
      isRunning: task.isRunning,
      isDone: isDone,
      isError: isError,
      actionLabel: task.isRunning
          ? l10n.stockCountBackgroundViewProgress
          : (isDone ? l10n.stockCountBackgroundViewResult : null),
      onAction: (task.isRunning || isDone) ? onOpen : null,
      onDismiss: task.isRunning ? null : onDismiss,
    );
  }
}

class _OperationBannerCard extends StatelessWidget {
  const _OperationBannerCard({
    required this.title,
    required this.isRunning,
    required this.isDone,
    required this.isError,
    this.subtitle,
    this.progressFraction,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  final String title;
  final String? subtitle;
  final double? progressFraction;
  final bool isRunning;
  final bool isDone;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Material(
        color: isError ? scheme.errorContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (isRunning)
                      const AppLoading(size: AppIconSize.sm)
                    else
                      Icon(
                        isError
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        size: AppIconSize.sm,
                        color: isError
                            ? scheme.error
                            : context.semanticColors.success,
                      ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (actionLabel != null && onAction != null)
                      TextButton(
                        onPressed: onAction,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(actionLabel!),
                      ),
                    if (onDismiss != null)
                      IconButton(
                        onPressed: onDismiss,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: isError
                          ? scheme.onErrorContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (isRunning) ...[
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: LinearProgressIndicator(
                      value: progressFraction,
                      minHeight: 4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _phaseSubtitle(
  AppLocalizations l10n,
  StockOperationProgress? progress, {
  required bool isMerge,
}) {
  final phaseLabel = switch (progress?.phase) {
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
  if (progress != null && progress.total > 0) {
    return '$phaseLabel • ${l10n.stockCountOperationItemsProgress(progress.processed, progress.total)}';
  }
  return phaseLabel;
}
