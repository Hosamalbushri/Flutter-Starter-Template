import 'dart:typed_data';

import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';
import '../../domain/usecases/import_wallet_files_usecase.dart';
import '../../locator.dart';
import '../import/wallet_import_task_manager.dart';

/// Full-screen import workflow matching `UnifiedImportScreen`'s exact 3-step
/// visual layout (`_ImportStepIndicator`, `surfaceContainerLow` stage with
/// `_StageCard`s, gradient upload hero, and rounded `_ImportBottomActionBar`),
/// while supporting multi-file irregular wallet statements and background tasks.
class WalletImportScreen extends StatefulWidget {
  const WalletImportScreen({
    super.key,
    this.importUseCase,
    this.groupingOptions = const LedgerGroupingOptions(),
    this.onImportCompleted,
  });

  final ImportWalletFilesUseCase? importUseCase;
  final LedgerGroupingOptions groupingOptions;
  final VoidCallback? onImportCompleted;

  static Future<void> open(
    BuildContext context, {
    ImportWalletFilesUseCase? importUseCase,
    LedgerGroupingOptions groupingOptions = const LedgerGroupingOptions(),
    VoidCallback? onImportCompleted,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => WalletImportScreen(
          importUseCase: importUseCase,
          groupingOptions: groupingOptions,
          onImportCompleted: onImportCompleted,
        ),
      ),
    );
  }

  @override
  State<WalletImportScreen> createState() => _WalletImportScreenState();
}

class _WalletImportScreenState extends State<WalletImportScreen> {
  final List<({String name, Uint8List bytes})> _selectedFiles = [];
  WalletLedgerCoverage? _coverage;

  @override
  void initState() {
    super.initState();
    _loadCoverage();
  }

  Future<void> _loadCoverage() async {
    if (!getIt.isRegistered<WalletStatementsRepository>()) return;
    final coverage = await getIt<WalletStatementsRepository>().getCoverage();
    if (!mounted) return;
    setState(() => _coverage = coverage);
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.year}';

  String _formatDateTime(DateTime dt) =>
      '${_formatDate(dt)} '
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';

  Future<void> _pickFiles() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xls'],
    );
    if (files.isEmpty || !mounted) return;

    final picked = <({String name, Uint8List bytes})>[];
    for (final f in files) {
      picked.add((name: f.name, bytes: await f.readAsBytes()));
    }
    if (!mounted) return;
    setState(() {
      WalletImportTaskManager.instance.clear();
      _selectedFiles
        ..clear()
        ..addAll(picked);
    });
  }

  void _reset() {
    WalletImportTaskManager.instance.clear();
    setState(() => _selectedFiles.clear());
  }

  void _startImport() {
    if (_selectedFiles.isEmpty) return;
    final useCase = widget.importUseCase ?? getIt<ImportWalletFilesUseCase>();
    WalletImportTaskManager.instance.startImport(
      useCase: useCase,
      filesBytes: [for (final f in _selectedFiles) f.bytes],
      fileNames: [for (final f in _selectedFiles) f.name],
      groupingOptions: widget.groupingOptions,
      onCompleted: () {
        _loadCoverage();
        widget.onImportCompleted?.call();
      },
    );
  }

  void _openSchemaGuide() {
    final l10n = context.l10n;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.documentImportGuideTitle,
                style: context.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _WalletStatementGuideTable(isRtl: isRtl),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return ListenableBuilder(
      listenable: WalletImportTaskManager.instance,
      builder: (context, _) {
        final task = WalletImportTaskManager.instance.currentTask;
        final isRunning = task != null && task.isRunning;
        final hasReport = task != null && task.summary != null;
        final canCommit = !isRunning && !hasReport && _selectedFiles.isNotEmpty;

        return AppScaffold(
          title: l10n.walletStatementsImportScreenTitle,
          padding: EdgeInsets.zero,
          actions: [
            IconButton(
              tooltip: l10n.documentImportGuideTitle,
              onPressed: _openSchemaGuide,
              icon: const Icon(Icons.help_outline_rounded),
            ),
          ],
          body: Column(
            children: [
              Expanded(
                child: ColoredBox(
                  color: colorScheme.surfaceContainerLow,
                  child: _buildStage(context, l10n, colorScheme, task),
                ),
              ),
              _ImportBottomActionBar(
                isLoading: isRunning,
                canCommit: canCommit,
                hasReport: hasReport,
                onSelectFile: _pickFiles,
                onCommitImport: _startImport,
                onReset: _reset,
                onDone: () {
                  WalletImportTaskManager.instance.clear();
                  Navigator.of(context).maybePop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStage(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
    WalletImportTaskState? task,
  ) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final isRunning = task != null && task.isRunning;
    final summary = task?.summary;
    final errorMessage = task?.errorMessage;
    final wasCancelled = task?.wasCancelled ?? false;

    final currentStep = summary != null
        ? 2
        : (_selectedFiles.isNotEmpty || isRunning)
        ? 1
        : 0;

    if (_selectedFiles.isEmpty &&
        !isRunning &&
        summary == null &&
        errorMessage == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _ImportStepIndicator(currentStep: currentStep, isRtl: isRtl),
          const SizedBox(height: AppSpacing.md),
          if (_coverage case final cov?
              when cov.hasData || cov.lastImportAt != null) ...[
            _StageCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'نطاق السجل المحاسبي المحفوظ',
                        style: context.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      if (cov.firstTransactionDate != null)
                        _MetricPill(
                          label: 'أول تاريخ حركة',
                          value: _formatDate(cov.firstTransactionDate!),
                        ),
                      if (cov.lastTransactionDate != null)
                        _MetricPill(
                          label: 'آخر تاريخ حركة',
                          value: _formatDate(cov.lastTransactionDate!),
                        ),
                      if (cov.lastImportAt != null)
                        _MetricPill(
                          label: 'تاريخ آخر استيراد',
                          value: _formatDateTime(cov.lastImportAt!),
                        ),
                    ],
                  ),
                  if (cov.lastTransactionDate != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'للحفاظ على التسلسل المحاسبي، يُنصح بأن يبدأ الكشف الجديد من تاريخ ${_formatDate(cov.lastTransactionDate!)} أو قبله.',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (wasCancelled) ...[
            _StageCard(
              child: Text(
                l10n.walletStatementsImportCancelledMessage,
                style: context.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colorScheme.primaryContainer.withValues(alpha: 0.25),
                  colorScheme.surface,
                ],
              ),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.25),
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.shadow.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_upload_outlined,
                    size: 28,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.documentImportSelectFileHint,
                  textAlign: TextAlign.center,
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'XLSX • XLS',
                  style: context.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _StageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        Icons.table_chart_outlined,
                        size: 18,
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.documentImportGuideTitle,
                        style: context.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _WalletStatementGuideTable(isRtl: isRtl),
              ],
            ),
          ),
        ],
      );
    }

    final fileNames = _selectedFiles.isNotEmpty
        ? [for (final f in _selectedFiles) f.name]
        : (task?.fileNames ?? const <String>[]);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _ImportStepIndicator(currentStep: currentStep, isRtl: isRtl),
        const SizedBox(height: AppSpacing.md),
        if (fileNames.isNotEmpty)
          _StageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.walletStatementsSelectedFilesTitle(fileNames.length),
                  style: context.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < fileNames.length; i++) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.insert_drive_file_outlined,
                        color: colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          fileNames[i],
                          style: context.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          fileNames[i].split('.').last.toUpperCase(),
                          style: context.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (!isRunning &&
                          summary == null &&
                          i < _selectedFiles.length)
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() {
                            _selectedFiles.removeAt(i);
                          }),
                        ),
                    ],
                  ),
                  if (i < fileNames.length - 1) const Divider(height: 12),
                ],
              ],
            ),
          ),
        if (isRunning) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: _buildProgressContent(context, l10n, colorScheme, task),
          ),
        ],
        if (errorMessage != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: Text(
              errorMessage,
              style: context.textTheme.bodyMedium?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ),
        ],
        if (summary != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: _buildSummaryContent(context, l10n, colorScheme, summary),
          ),
        ],
      ],
    );
  }

  Widget _buildProgressContent(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
    WalletImportTaskState task,
  ) {
    final p = task.progress;
    final phaseLabel = switch (p?.phase) {
      DocumentPhase.parsing => l10n.walletStatementsImportPhaseParsing(
        (p?.current ?? 0) + 1,
        p?.total ?? task.fileNames.length,
      ),
      DocumentPhase.committing => l10n.walletStatementsImportPhaseCommitting,
      _ => l10n.walletStatementsImportPhaseReading,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(value: p?.fraction),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    phaseLabel,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (p?.message != null && p!.message!.isNotEmpty)
                    Text(
                      p.message!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.walletStatementsRunInBackgroundNote,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: WalletImportTaskManager.instance.cancel,
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryContent(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
    WalletImportSummary summary,
  ) {
    final hasFailures = summary.failedFiles.isNotEmpty;
    final hasGaps = summary.gapWarnings.isNotEmpty;
    final statusColor = (hasFailures || hasGaps)
        ? context.semanticColors.warning
        : context.semanticColors.success;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              (hasFailures || hasGaps)
                  ? Icons.warning_amber_rounded
                  : Icons.check_circle_rounded,
              color: statusColor,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                l10n.documentImportSummaryTitle,
                style: context.textTheme.titleSmall?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _MetricPill(
              label: l10n.walletStatementsNewMovementsLabel,
              value: '${summary.newTransactionsCount}',
            ),
            _MetricPill(
              label: l10n.walletStatementsDuplicatesSkippedLabel,
              value: '${summary.duplicatesSkippedCount}',
            ),
            _MetricPill(
              label: l10n.walletStatementsAccountsAffectedLabel,
              value: '${summary.accountsAffectedCount}',
            ),
            if (hasFailures)
              _MetricPill(
                label: l10n.walletStatementsFailedFilesTitle,
                value: '${summary.failedFiles.length}',
              ),
          ],
        ),
        if (hasFailures) ...[
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.walletStatementsFailedFilesTitle,
            style: context.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.error,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final err in summary.failedFiles)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                '${err.fileName}: ${err.message}',
                style: context.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                ),
              ),
            ),
        ],
        if (hasGaps) ...[
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'تنبيه التسلسل المحاسبي',
            style: context.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: context.semanticColors.warning,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final gap in summary.gapWarnings)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                'الملف ${gap.fileName} يبدأ من ${_formatDate(gap.incomingStartDate)} بينما آخر حركة محفوظة بتاريخ ${_formatDate(gap.previousLastDate)} (فجوة ${gap.missingDays} يوم).',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.semanticColors.warning,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _ImportStepIndicator extends StatelessWidget {
  const _ImportStepIndicator({required this.currentStep, required this.isRtl});

  final int currentStep;
  final bool isRtl;

  @override
  Widget build(BuildContext context) {
    final steps = isRtl
        ? const ['اختيار الملف', 'المعاينة', 'الاكتمال']
        : const ['Choose File', 'Review', 'Complete'];

    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: _StepPill(
              index: i + 1,
              label: steps[i],
              isActive: i == currentStep,
              isCompleted: i < currentStep,
            ),
          ),
          if (i < steps.length - 1) const SizedBox(width: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.index,
    required this.label,
    required this.isActive,
    required this.isCompleted,
  });

  final int index;
  final String label;
  final bool isActive;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final bgColor = isActive
        ? colorScheme.primaryContainer
        : isCompleted
        ? colorScheme.secondaryContainer.withValues(alpha: 0.7)
        : colorScheme.surface;
    final fgColor = isActive
        ? colorScheme.onPrimaryContainer
        : isCompleted
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: isActive
              ? colorScheme.primary.withValues(alpha: 0.4)
              : colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isCompleted)
            Icon(Icons.check_circle_rounded, size: 14, color: fgColor)
          else
            Text(
              '$index.',
              style: context.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: fgColor,
              ),
            ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletStatementGuideTable extends StatelessWidget {
  const _WalletStatementGuideTable({required this.isRtl});

  final bool isRtl;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final borderColor = colorScheme.outlineVariant.withValues(alpha: 0.7);
    const cols = [
      'مدين',
      'دائن',
      'العملة',
      'التاريخ',
      'العملية',
      'الرصيد',
      'الرقم المرجعي',
      'البيان',
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: borderColor, width: 0.8),
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.35),
              ),
              children: [
                for (final col in cols)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Text(
                      col,
                      style: context.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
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

class _ImportBottomActionBar extends StatelessWidget {
  const _ImportBottomActionBar({
    required this.isLoading,
    required this.canCommit,
    required this.hasReport,
    required this.onSelectFile,
    required this.onCommitImport,
    required this.onReset,
    required this.onDone,
  });

  final bool isLoading;
  final bool canCommit;
  final bool hasReport;
  final VoidCallback onSelectFile;
  final VoidCallback onCommitImport;
  final VoidCallback onReset;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: hasReport
            ? Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReset,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(l10n.documentImportSelectFile),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: onDone,
                      child: Text(l10n.documentImportCloseButton),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isLoading ? null : onSelectFile,
                      icon: const Icon(Icons.folder_open_rounded, size: 18),
                      label: Text(l10n.documentImportSelectFile),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: canCommit ? onCommitImport : null,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(l10n.documentImportCommitButton),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
