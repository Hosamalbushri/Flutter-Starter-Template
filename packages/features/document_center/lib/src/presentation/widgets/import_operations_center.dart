import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

/// Presentation widget displaying real-time background import operations,
/// progress indicators, cancellation controls, metrics, and execution history.
class ImportOperationsCenter extends StatelessWidget {
  const ImportOperationsCenter({
    super.key,
    this.manager,
    this.onRetryJob,
  });

  final ImportJobManager? manager;
  final void Function(ImportJob job)? onRetryJob;

  @override
  Widget build(BuildContext context) {
    final effectiveManager = manager ?? ImportJobManager.instance;
    final l10n = context.l10n;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    return StreamBuilder<List<ImportJob>>(
      stream: effectiveManager.allJobsStream,
      initialData: effectiveManager.allJobs,
      builder: (context, snapshot) {
        final jobs = snapshot.data ?? [];
        final activeJobs = jobs.where((j) => j.isActive).toList();
        final historyJobs = jobs.where((j) => j.isFinished).toList();

        if (jobs.isEmpty) {
          return const SizedBox.shrink();
        }

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.sync_alt,
                    color: colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.documentImportOperationsCenterTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (historyJobs.isNotEmpty)
                    TextButton(
                      onPressed: effectiveManager.clearCompletedJobs,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(l10n.documentImportClearHistory),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Active jobs section
              if (activeJobs.isNotEmpty) ...[
                Text(
                  l10n.documentImportActiveJobs,
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                ...activeJobs.map(
                  (job) => _buildActiveJobCard(context, job, effectiveManager),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],

              // History jobs section
              if (historyJobs.isNotEmpty) ...[
                Text(
                  l10n.documentImportJobHistory,
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                ...historyJobs
                    .take(5)
                    .map(
                      (job) => _buildHistoryJobCard(
                        context,
                        job,
                        effectiveManager,
                      ),
                    ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildActiveJobCard(
    BuildContext context,
    ImportJob job,
    ImportJobManager mgr,
  ) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final title = '${job.datasetLabel}: ${job.fileName}';
    final percentLabel = '${(job.progressFraction * 100).toInt()}%';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _buildStatusChip(context, job.status),
              IconButton(
                icon: const Icon(Icons.cancel_outlined, size: 18),
                tooltip: l10n.documentImportCancelButton,
                onPressed: () => mgr.cancelJob(job.id),
                visualDensity: VisualDensity.compact,
                color: colorScheme.error,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LinearProgressIndicator(
            value: job.progressFraction > 0 ? job.progressFraction : null,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                job.progress?.message ??
                    l10n.documentImportBackgroundNotification(
                      job.processedCount,
                      job.totalRows > 0 ? job.totalRows : job.processedCount,
                    ),
                style: textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
              Text(
                percentLabel,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryJobCard(
    BuildContext context,
    ImportJob job,
    ImportJobManager manager,
  ) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final historyTitle = '${job.datasetLabel}: ${job.fileName}';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  historyTitle,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _buildStatusChip(context, job.status),
              if ((job.status == ImportJobStatus.failed ||
                      job.status == ImportJobStatus.cancelled) &&
                  (onRetryJob != null ||
                      (job.id.startsWith('stream_job_') &&
                          manager.getJob(job.id) != null)))
                IconButton(
                  icon: const Icon(Icons.refresh, size: 18),
                  tooltip: l10n.documentImportRetryButton,
                  onPressed: () {
                    if (job.id.startsWith('stream_job_')) {
                      manager.retryStreamingJob(job.id);
                    } else {
                      onRetryJob?.call(job);
                    }
                  },
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: AppSpacing.md,
            children: [
              if (job.importedCount > 0)
                Text(
                  l10n.documentImportCreatedCount(job.importedCount),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.semanticColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (job.skippedCount > 0)
                Text(
                  l10n.documentImportSkippedCount(job.skippedCount),
                  style: TextStyle(
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (job.failedCount > 0)
                Text(
                  l10n.documentImportFailedCount(job.failedCount),
                  style: TextStyle(
                    fontSize: 11,
                    color: colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (job.failureReason != null) ...[
            const SizedBox(height: 2),
            Text(
              job.failureReason!,
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.error,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (job.unmappedColumns.isNotEmpty) ...[
            const SizedBox(height: 2),
            Builder(
              builder: (context) {
                final unmappedText =
                    '${l10n.documentImportUnmappedColumns}: '
                    '${job.unmappedColumns.join(', ')}';
                return Text(
                  unmappedText,
                  style: TextStyle(
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusChip(BuildContext context, ImportJobStatus status) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    final (color, label) = switch (status) {
      ImportJobStatus.pending => (
        colorScheme.outline,
        l10n.documentImportStatusPending,
      ),
      ImportJobStatus.validating => (
        colorScheme.primary,
        l10n.documentImportStatusValidating,
      ),
      ImportJobStatus.running => (
        colorScheme.primary,
        l10n.documentImportStatusRunning,
      ),
      ImportJobStatus.completed => (
        context.semanticColors.success,
        l10n.documentImportStatusCompleted,
      ),
      ImportJobStatus.failed => (
        colorScheme.error,
        l10n.documentImportStatusFailed,
      ),
      ImportJobStatus.cancelled => (
        colorScheme.onSurfaceVariant,
        l10n.documentImportStatusCancelled,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xs),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
