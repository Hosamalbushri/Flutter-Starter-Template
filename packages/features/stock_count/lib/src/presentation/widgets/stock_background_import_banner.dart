import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:shared_ui/shared_ui.dart';

/// Live progress banner shown when a stock import is running or finished in
/// the background for a session.
class StockBackgroundImportBanner extends StatelessWidget {
  const StockBackgroundImportBanner({
    super.key,
    required this.taskKey,
    required this.onOpenImport,
  });

  final String taskKey;
  final VoidCallback onOpenImport;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: UnifiedImportTaskManager.instance,
      builder: (context, _) {
        final task = UnifiedImportTaskManager.instance.taskFor(taskKey);
        if (task == null) return const SizedBox.shrink();

        final isError = task.errorMessage != null && !task.isRunning;
        final isDone = !task.isRunning && task.report != null;
        final pct = task.progress?.fraction != null
            ? ' (${(task.progress!.fraction! * 100).round()}%)'
            : '';

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Material(
            color: isError
                ? colors.errorContainer
                : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              onTap: onOpenImport,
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
                        Icon(
                          isError
                              ? Icons.error_outline_rounded
                              : (isDone
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.downloading_rounded),
                          size: 18,
                          color: isError
                              ? colors.error
                              : (isDone
                                    ? context.semanticColors.success
                                    : colors.primary),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            task.isRunning
                                ? (isRtl
                                      ? 'استيراد بالخلفية: ${task.fileName}$pct'
                                      : 'Importing: ${task.fileName}$pct')
                                : isError
                                ? (isRtl
                                      ? 'تعذّر إكمال الاستيراد: ${task.fileName}'
                                      : 'Import failed: ${task.fileName}')
                                : (isRtl
                                      ? 'اكتمل الاستيراد: ${task.report!.importedCount} صنف'
                                      : 'Imported ${task.report!.importedCount} items'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        TextButton(
                          onPressed: onOpenImport,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(
                            task.isRunning
                                ? (isRtl ? 'متابعة التقدم' : 'View Progress')
                                : (isRtl ? 'عرض التقرير' : 'View Report'),
                          ),
                        ),
                        if (!task.isRunning)
                          IconButton(
                            onPressed: () => UnifiedImportTaskManager.instance
                                .clearTask(taskKey),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    if (task.isRunning) ...[
                      const SizedBox(height: AppSpacing.xs),
                      LinearProgressIndicator(
                        value: task.progress?.fraction,
                        minHeight: 3,
                      ),
                      if ((task.progress?.message ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          task.progress?.message ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
