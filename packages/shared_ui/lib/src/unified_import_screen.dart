// fst:document:engine:start
import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';

import 'entitlements_scope.dart';
import 'feature_gate.dart';

/// Snapshot of an active or recently finished background import task.
@immutable
class UnifiedImportTaskState {
  const UnifiedImportTaskState({
    required this.taskKey,
    required this.fileName,
    required this.isRunning,
    required this.cancellationToken,
    this.progress,
    this.report,
    this.errorMessage,
  });

  final String taskKey;
  final String fileName;
  final bool isRunning;
  final CancellationToken cancellationToken;
  final DocumentProgress? progress;
  final ImportResultReport? report;
  final String? errorMessage;

  UnifiedImportTaskState copyWith({
    bool? isRunning,
    DocumentProgress? progress,
    ImportResultReport? report,
    String? errorMessage,
    bool clearError = false,
  }) {
    return UnifiedImportTaskState(
      taskKey: taskKey,
      fileName: fileName,
      isRunning: isRunning ?? this.isRunning,
      cancellationToken: cancellationToken,
      progress: progress ?? this.progress,
      report: report ?? this.report,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Coordinates background-capable import tasks across navigation pops so users
/// can leave [UnifiedImportScreen] and return to follow live progress.
class UnifiedImportTaskManager extends ChangeNotifier {
  UnifiedImportTaskManager._();

  static final UnifiedImportTaskManager instance = UnifiedImportTaskManager._();

  final Map<String, UnifiedImportTaskState> _tasks =
      <String, UnifiedImportTaskState>{};

  UnifiedImportTaskState? taskFor(String taskKey) => _tasks[taskKey];

  Future<void> runTask({
    required String taskKey,
    required String fileName,
    required UnifiedImportConfig config,
    required List<int>? bytes,
    required String? filePath,
    required String format,
    required DuplicatePolicy duplicatePolicy,
  }) async {
    _tasks[taskKey]?.cancellationToken.cancel();
    final token = CancellationToken();
    _tasks[taskKey] = UnifiedImportTaskState(
      taskKey: taskKey,
      fileName: fileName,
      isRunning: true,
      cancellationToken: token,
    );
    notifyListeners();

    try {
      final report = await config.onCommitImport(
        bytes: bytes,
        filePath: filePath,
        format: format,
        duplicatePolicy: duplicatePolicy,
        cancellationToken: token,
        onProgress: (progress) {
          final current = _tasks[taskKey];
          if (current == null ||
              !identical(current.cancellationToken, token)) {
            return;
          }
          _tasks[taskKey] = current.copyWith(progress: progress);
          notifyListeners();
        },
      );
      config.onImportCompleted?.call();
      final current = _tasks[taskKey];
      if (current == null || !identical(current.cancellationToken, token)) {
        return;
      }
      _tasks[taskKey] = current.copyWith(
        isRunning: false,
        report: report,
        clearError: true,
      );
      notifyListeners();
    } on Exception catch (e) {
      final current = _tasks[taskKey];
      if (current == null || !identical(current.cancellationToken, token)) {
        return;
      }
      _tasks[taskKey] = current.copyWith(
        isRunning: false,
        errorMessage: e.toString(),
      );
      notifyListeners();
    }
  }

  void cancelTask(String taskKey) {
    final current = _tasks.remove(taskKey);
    current?.cancellationToken.cancel();
    if (current != null) {
      notifyListeners();
    }
  }

  void clearTask(String taskKey) {
    if (_tasks.remove(taskKey) != null) {
      notifyListeners();
    }
  }
}

/// Entry point for opening the unified full-screen import workflow from any
/// feature package.
abstract final class UnifiedImportHelper {
  /// Opens [UnifiedImportScreen] on the root navigator so shell bottom
  /// navigation bars stay hidden.
  static Future<void> openImport(
    BuildContext context, {
    required UnifiedImportConfig config,
  }) {
    return Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => UnifiedImportScreen(config: config),
      ),
    );
  }
}

/// Unified full-screen import workflow matching the unified report preview
/// layout: clean top bar with schema guide, `surfaceContainerLow` framed stage,
/// live progress/mapping/report cards, and rounded bottom action bar.
class UnifiedImportScreen extends StatefulWidget {
  const UnifiedImportScreen({
    super.key,
    required this.config,
  });

  final UnifiedImportConfig config;

  @override
  State<UnifiedImportScreen> createState() => _UnifiedImportScreenState();
}

class _UnifiedImportScreenState extends State<UnifiedImportScreen> {
  final DocumentFormatRegistry _registry = DocumentFormatRegistry.standard();

  String? _fileName;
  String? _filePath;
  List<int>? _fileBytes;
  String? _detectedFormat;
  ImportPlan? _plan;
  ImportResultReport? _report;
  late DuplicatePolicy _policy;
  bool _isLoading = false;
  bool _isExplicitlyCancelled = false;
  String? _errorMessage;
  CancellationToken? _activeCancellationToken;
  DocumentProgress? _progress;

  bool get _canCommit =>
      !_isLoading &&
      _report == null &&
      (_filePath != null || (_plan != null && _plan!.canCommit));

  String get _taskKey =>
      widget.config.taskKey ??
      '${widget.config.importDefinition.targetDefinition.id}:${widget.config.title}';

  @override
  void initState() {
    super.initState();
    _policy = widget.config.initialDuplicatePolicy;
    UnifiedImportTaskManager.instance.addListener(_syncFromTaskManager);
    final existingTask = UnifiedImportTaskManager.instance.taskFor(_taskKey);
    if (existingTask != null) {
      _applyTaskState(existingTask);
    }
    final bytes = widget.config.initialBytes;
    final name = widget.config.initialFileName;
    if (existingTask == null && bytes != null && name != null) {
      Future.microtask(() => _inspectBytes(name, bytes));
    }
  }

  void _syncFromTaskManager() {
    if (!mounted) return;
    final task = UnifiedImportTaskManager.instance.taskFor(_taskKey);
    if (task == null) return;
    setState(() => _applyTaskState(task));
  }

  void _applyTaskState(UnifiedImportTaskState task) {
    _fileName = task.fileName;
    _isLoading = task.isRunning;
    _progress = task.progress;
    _report = task.report;
    _errorMessage = task.errorMessage;
    _activeCancellationToken = task.isRunning ? task.cancellationToken : null;
    if (!task.isRunning && task.report != null) {
      _fileBytes = null;
      _filePath = null;
      _plan = null;
    }
  }

  @override
  void dispose() {
    UnifiedImportTaskManager.instance.removeListener(_syncFromTaskManager);
    if (_isExplicitlyCancelled) {
      _activeCancellationToken?.cancel();
    }
    super.dispose();
  }

  void _cancelActiveOperation() {
    _isExplicitlyCancelled = true;
    _activeCancellationToken?.cancel();
    UnifiedImportTaskManager.instance.cancelTask(_taskKey);
  }

  void _updateProgress(
    CancellationToken token,
    DocumentProgress progress,
  ) {
    if (!mounted || !identical(_activeCancellationToken, token)) return;
    setState(() => _progress = progress);
  }

  void _reset() {
    _activeCancellationToken?.cancel();
    UnifiedImportTaskManager.instance.clearTask(_taskKey);
    setState(() {
      _fileName = null;
      _filePath = null;
      _fileBytes = null;
      _detectedFormat = null;
      _plan = null;
      _report = null;
      _errorMessage = null;
      _progress = null;
      _isLoading = false;
    });
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: widget.config.allowedExtensions,
      );
      if (result.isEmpty) return;

      final file = result.first;
      final path = file.path;
      final ext = file.name.split('.').last.toLowerCase();

      if (path != null &&
          (ext == 'csv' || ext == 'tsv' || ext == 'xlsx' || ext == 'json')) {
        _selectStreamingFile(file.name, path, ext);
        return;
      }

      final bytes = await file.readAsBytes();
      await _inspectBytes(file.name, bytes);
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _selectStreamingFile(String fileName, String path, String ext) {
    _activeCancellationToken?.cancel();
    _isExplicitlyCancelled = false;
    setState(() {
      _fileName = fileName;
      _filePath = path;
      _fileBytes = null;
      _detectedFormat = ext;
      _isLoading = false;
      _errorMessage = null;
      _report = null;
      _plan = null;
      _progress = null;
    });
  }

  Future<void> _inspectBytes(String fileName, List<int> bytes) async {
    final ext = fileName.split('.').last.toLowerCase();
    _activeCancellationToken?.cancel();
    final token = CancellationToken();
    _activeCancellationToken = token;
    _isExplicitlyCancelled = false;

    setState(() {
      _fileName = fileName;
      _filePath = null;
      _fileBytes = bytes;
      _detectedFormat = ext;
      _isLoading = true;
      _errorMessage = null;
      _report = null;
      _plan = null;
      _progress = null;
    });

    try {
      final adapter = _registry.getImportAdapter(ext);
      final plan = await adapter.preparePlan(
        bytes,
        widget.config.importDefinition,
        cancellationToken: token,
        onProgress: (progress) => _updateProgress(token, progress),
      );
      if (mounted && identical(_activeCancellationToken, token)) {
        setState(() {
          _plan = plan;
          _isLoading = false;
          _activeCancellationToken = null;
        });
      }
    } on Exception catch (e) {
      if (mounted && identical(_activeCancellationToken, token)) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
          _activeCancellationToken = null;
        });
      }
    }
  }

  Future<void> _commitImport() async {
    if (_isLoading || _report != null) return;
    final format = _detectedFormat;
    if (format == null) return;
    if (_fileBytes == null && _filePath == null) return;

    _activeCancellationToken?.cancel();
    _isExplicitlyCancelled = false;

    await UnifiedImportTaskManager.instance.runTask(
      taskKey: _taskKey,
      fileName: _fileName ?? format,
      config: widget.config,
      bytes: _fileBytes,
      filePath: _filePath,
      format: format,
      duplicatePolicy: _policy,
    );
  }

  Future<void> _openSchemaGuide() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ImportSchemaGuideSheet(
        definition: widget.config.importDefinition,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return AppScaffold(
      title: widget.config.title,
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
          if (widget.config.showQuotaBanner)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: QuotaUsageBanner(
                quotaKey: QuotaKey.documents,
                label: l10n.activationDocumentsQuota,
                unlimitedLabel: l10n.activationUnlimited,
                upgradeLabel: l10n.activationUpgradeButton,
                onUpgradeTap: () => context.push<void>('/activation'),
              ),
            ),
          Expanded(
            child: ColoredBox(
              color: colorScheme.surfaceContainerLow,
              child: _buildStage(context, l10n, colorScheme),
            ),
          ),
          _ImportBottomActionBar(
            isLoading: _isLoading,
            canCommit: _canCommit,
            hasReport: _report != null,
            onSelectFile: _pickFile,
            onCommitImport: _commitImport,
            onReset: _reset,
            onDone: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  Widget _buildStage(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
  ) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final currentStep = _report != null
        ? 2
        : (_fileName != null || _plan != null || _isLoading)
        ? 1
        : 0;

    if (_fileName == null &&
        _plan == null &&
        _report == null &&
        !_isLoading &&
        _errorMessage == null) {
      final columns = widget.config.importDefinition.targetDefinition.columns;

      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _ImportStepIndicator(currentStep: currentStep, isRtl: isRtl),
          const SizedBox(height: AppSpacing.md),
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
                  widget.config.allowedExtensions
                      .map((e) => e.toUpperCase())
                      .join(' • '),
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
                Text(
                  isRtl
                      ? '• اجعل الصف الأول يحتوي على أسماء الأعمدة التالية (بترميز UTF-8).\n'
                            '• يمكنك الاستيراد بصيغة CSV أو Excel (XLSX) أو JSON.'
                      : '• Put the column headers below in the first row (UTF-8 encoding).\n'
                            '• Supported formats: CSV, Excel (XLSX), or JSON.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
                if (columns.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isRtl
                              ? 'مثال لشكل الجدول في Excel:'
                              : 'Excel table layout example:',
                          style: context.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                        ),
                        onPressed: () {
                          final headers = columns.map((c) => c.id).join(',');
                          Clipboard.setData(ClipboardData(text: headers));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isRtl
                                    ? 'تم نسخ أسماء الأعمدة'
                                    : 'Column headers copied',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: Text(
                          isRtl ? 'نسخ الترويسة' : 'Copy headers',
                          style: context.textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _ExcelPreviewTable(columns: columns, isRtl: isRtl),
                ],
                const SizedBox(height: AppSpacing.md),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.sm),
                _ImportColumnsList(
                  definition: widget.config.importDefinition,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _ImportStepIndicator(currentStep: currentStep, isRtl: isRtl),
        const SizedBox(height: AppSpacing.md),
        if (_fileName != null)
          _StageCard(
            child: Row(
              children: [
                Icon(
                  Icons.insert_drive_file_outlined,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _fileName!,
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_detectedFormat != null)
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
                      _detectedFormat!.toUpperCase(),
                      style: context.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (_isLoading) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(value: _progress?.fraction),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _progress?.message ?? '',
                        style: context.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: _cancelActiveOperation,
                      child: Text(l10n.commonCancel),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(l10n.documentImportContinueBackground),
                ),
              ],
            ),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(
              _errorMessage!,
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        ],
        if ((_filePath != null || _plan != null) && _report == null) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.documentImportDuplicatePolicyLabel,
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final policy in DuplicatePolicy.values)
                      ChoiceChip(
                        label: Text(_policyLabel(l10n, policy)),
                        selected: _policy == policy,
                        onSelected: (selected) {
                          if (selected) setState(() => _policy = policy);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (_plan case final plan? when _report == null) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.documentImportPreviewTitle,
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: _MetricPill(
                        label: l10n.documentImportValidRows(plan.validCount),
                        value: '${plan.validCount}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _MetricPill(
                        label: l10n.documentImportInvalidRows(
                          plan.invalidCount,
                        ),
                        value: '${plan.invalidCount}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (_report case final report?) ...[
          const SizedBox(height: AppSpacing.sm),
          _StageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: context.semanticColors.success,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        l10n.documentImportSuccessMessage(report.importedCount),
                        style: context.textTheme.titleSmall?.copyWith(
                          color: context.semanticColors.success,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.documentImportSummaryTitle,
                  style: context.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _MetricPill(
                      label: l10n.documentImportCreatedCount(
                        report.createdCount,
                      ),
                      value: '${report.createdCount}',
                    ),
                    _MetricPill(
                      label: l10n.documentImportUpdatedCount(
                        report.updatedCount,
                      ),
                      value: '${report.updatedCount}',
                    ),
                    _MetricPill(
                      label: l10n.documentImportSkippedCount(
                        report.skippedCount,
                      ),
                      value: '${report.skippedCount}',
                    ),
                    if (report.failedCount > 0)
                      _MetricPill(
                        label: l10n.documentImportFailedCount(
                          report.failedCount,
                        ),
                        value: '${report.failedCount}',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _policyLabel(AppLocalizations l10n, DuplicatePolicy policy) =>
      switch (policy) {
        DuplicatePolicy.skip => l10n.documentImportPolicySkip,
        DuplicatePolicy.update => l10n.documentImportPolicyUpdate,
        DuplicatePolicy.create => l10n.documentImportPolicyCreate,
      };
}

class _ImportStepIndicator extends StatelessWidget {
  const _ImportStepIndicator({
    required this.currentStep,
    required this.isRtl,
  });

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

class _ExcelPreviewTable extends StatelessWidget {
  const _ExcelPreviewTable({
    required this.columns,
    required this.isRtl,
  });

  final List<DocumentColumn> columns;
  final bool isRtl;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final borderColor = colorScheme.outlineVariant.withValues(alpha: 0.7);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: TableBorder.all(color: borderColor, width: 0.8),
            children: [
              // Excel Column Letters (A, B, C, ...)
              TableRow(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                ),
                children: [
                  _cell(
                    context,
                    '',
                    color: colorScheme.onSurfaceVariant,
                    isHeaderMeta: true,
                  ),
                  for (var i = 0; i < columns.length; i++)
                    _cell(
                      context,
                      _columnLetter(i),
                      color: colorScheme.onSurfaceVariant,
                      isHeaderMeta: true,
                      alignCenter: true,
                    ),
                ],
              ),
              // Row 1: Column Headers
              TableRow(
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                ),
                children: [
                  _cell(
                    context,
                    '1',
                    color: colorScheme.onSurfaceVariant,
                    isHeaderMeta: true,
                    alignCenter: true,
                  ),
                  for (final col in columns)
                    _cell(
                      context,
                      col.isRequired ? '${col.id} *' : col.id,
                      bold: true,
                      color: colorScheme.onSurface,
                    ),
                ],
              ),
              // Row 2: Sample Data Row
              TableRow(
                decoration: BoxDecoration(color: colorScheme.surface),
                children: [
                  _cell(
                    context,
                    '2',
                    color: colorScheme.onSurfaceVariant,
                    isHeaderMeta: true,
                    alignCenter: true,
                  ),
                  for (final col in columns)
                    _cell(
                      context,
                      _sampleValue(col, isRtl),
                      color: colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _cell(
    BuildContext context,
    String text, {
    required Color color,
    bool bold = false,
    bool isHeaderMeta = false,
    bool alignCenter = false,
  }) {
    return Container(
      constraints: BoxConstraints(minWidth: isHeaderMeta ? 28 : 88),
      padding: EdgeInsets.symmetric(
        horizontal: isHeaderMeta ? 6 : 10,
        vertical: isHeaderMeta ? 4 : 6,
      ),
      alignment: alignCenter ? Alignment.center : Alignment.centerLeft,
      child: Text(
        text,
        style: context.textTheme.labelSmall?.copyWith(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: color,
          fontFamily: isHeaderMeta ? null : 'monospace',
        ),
      ),
    );
  }

  static String _columnLetter(int index) {
    var n = index;
    var result = '';
    while (n >= 0) {
      result = String.fromCharCode(65 + (n % 26)) + result;
      n = (n ~/ 26) - 1;
    }
    return result;
  }

  static String _sampleValue(DocumentColumn col, bool isRtl) =>
      switch (col.type) {
        ColumnType.text => isRtl ? 'مثال' : 'Sample',
        ColumnType.integer => '10',
        ColumnType.decimal => '25.50',
        ColumnType.date => '2026-01-15',
        ColumnType.dateTime => '2026-01-15 10:30',
        ColumnType.boolean => 'true',
      };
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      width: double.infinity,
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

class _ImportSchemaGuideSheet extends StatelessWidget {
  const _ImportSchemaGuideSheet({required this.definition});

  final ImportDefinition definition;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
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
            _ImportColumnsList(definition: definition),
          ],
        ),
      ),
    );
  }
}

class _ImportColumnsList extends StatelessWidget {
  const _ImportColumnsList({required this.definition});

  final ImportDefinition definition;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final col in definition.targetDefinition.columns)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  col.isRequired ? Icons.star_rounded : Icons.circle_outlined,
                  size: 14,
                  color: col.isRequired
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  col.label,
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  col.isRequired
                      ? '(${l10n.documentImportRequiredBadge})'
                      : '(${l10n.documentImportOptionalBadge})',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: col.isRequired
                        ? colorScheme.error
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                if (col.description != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      '- ${col.description}',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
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
    final limitMessage = l10n.activationQuotaExceeded(
      EntitlementsScope.maybeOf(context)?.quotaFor(QuotaKey.documents).limit ??
          0,
    );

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
                    child: QuotaActionGate(
                      quotaKey: QuotaKey.documents,
                      limitReachedTitle: l10n.activationUsageLimits,
                      limitReachedMessage: limitMessage,
                      upgradeLabel: l10n.activationUpgradeButton,
                      cancelLabel: l10n.commonCancel,
                      onUpgradeTap: () => context.push<void>('/activation'),
                      onPressed: onCommitImport,
                      builder: (context, gatedOnPressed) => FilledButton.icon(
                        onPressed: canCommit ? gatedOnPressed : null,
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: Text(l10n.documentImportCommitButton),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// fst:document:engine:end
