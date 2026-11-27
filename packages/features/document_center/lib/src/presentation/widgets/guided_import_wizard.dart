import 'dart:async';
import 'dart:io';

import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import 'import_schema_reference_card.dart';

/// Reusable multi-step Guided Import Wizard widget.
///
/// Steps:
/// 1. Guide & Schema instructions.
/// 2. Dataset & duplicate policy selection.
/// 3. File selection.
/// 4. Dynamic column mapping & verification.
/// 5. Data validation preview.
/// 6. Non-blocking background execution with progress and background continuation.
class GuidedImportWizard extends StatefulWidget {
  const GuidedImportWizard({
    required this.delegate,
    super.key,
    this.initialBytes,
    this.initialFileName,
    this.onImportCompleted,
    this.onContinueInBackground,
  });

  /// The domain or feature import delegate providing schema and execution.
  final DocumentImportDelegate delegate;

  /// Optional preloaded bytes for testing or programmatic feeds.
  final List<int>? initialBytes;

  /// Optional preloaded file name.
  final String? initialFileName;

  /// Callback when import finishes with success.
  final VoidCallback? onImportCompleted;

  /// Callback when user chooses to continue in background and dismiss the wizard.
  final VoidCallback? onContinueInBackground;

  @override
  State<GuidedImportWizard> createState() => _GuidedImportWizardState();
}

class _GuidedImportWizardState extends State<GuidedImportWizard> {
  final ImportJobManager _manager = ImportJobManager.instance;

  String? _fileName;
  String? _filePath;
  List<int>? _fileBytes;
  String? _format;
  bool _isStreaming = false;
  ImportJob? _activeJob;
  ImportPlan? _plan;
  DuplicatePolicy _policy = DuplicatePolicy.skip;
  Map<String, String> _customMappings = {};
  List<String> _detectedHeaders = [];
  bool _isValidating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialBytes != null && widget.initialFileName != null) {
      _loadFile(widget.initialFileName!, widget.initialBytes!);
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'json'],
      );

      if (result.isEmpty) return;
      final file = result.first;
      final path = file.path;
      final ext = file.name.split('.').last.toLowerCase();

      final delegate = widget.delegate;
      // Reject oversized buffered formats (especially XLSX) before asking the
      // platform picker to materialize the whole file in memory.
      final fileSizeBytes = path != null && File(path).existsSync()
          ? File(path).lengthSync()
          : await file.length() ?? file.lengthSync();
      if (fileSizeBytes == null) {
        throw const DocumentValidationFailure(
          'Could not determine the selected file size safely.',
        );
      }
      delegate.importDefinition.validateFileSize(fileSizeBytes);

      final isStreamingDelegate = delegate is StreamingDocumentImportDelegate;
      final supportsStreaming =
          isStreamingDelegate &&
          delegate.supportsStreamingFormat(ext) &&
          _manager.registry.isStreamingSupported(ext);

      if (path != null && supportsStreaming) {
        await _loadStreamingFile(file.name, path, fileSizeBytes);
      } else {
        final bytes = await file.readAsBytes();
        await _loadFile(file.name, bytes);
      }
    } on Exception catch (e) {
      setState(() => _errorMessage = e.toString());
    }
  }

  Future<void> _loadStreamingFile(
    String fileName,
    String filePath,
    int fileSizeBytes,
  ) async {
    final ext = fileName.split('.').last.toLowerCase();
    setState(() {
      _fileName = fileName;
      _filePath = filePath;
      _fileBytes = null;
      _isStreaming = true;
      _format = ext;
      _isValidating = true;
      _errorMessage = null;
      _plan = null;
      _customMappings = {};
    });

    try {
      final job = _manager.createStreamingJob(
        datasetId: widget.delegate.datasetId,
        datasetLabel: widget.delegate.datasetLabel,
        fileName: fileName,
        fileSizeBytes: fileSizeBytes,
        format: ext,
        duplicatePolicy: _policy,
      );

      final headers = await _manager.registry
          .getStreamingImportAdapter(ext)
          .inspectHeaders(
            FileStreamingImportSource(filePath),
            widget.delegate.importDefinition,
          );
      final initialMap = <String, String>{};
      final schema = widget.delegate.importDefinition;
      for (final h in headers) {
        final targetId = schema.resolveTargetColumnId(h);
        if (targetId != null) {
          initialMap[h] = targetId;
        }
      }

      setState(() {
        _activeJob = job;
        _detectedHeaders = headers;
        _customMappings = initialMap;
        _plan = ImportPlan(
          totalInspected: 1,
          validRows: [
            DocumentRow(
              index: 0,
              cells: {
                for (final col in schema.targetDefinition.columns)
                  col.id: TextDocumentValue(col.label),
              },
            ),
          ],
          invalidRows: const [],
          warnings: const [],
          canCommit: _mappingIsValid,
          unmappedColumns: headers
              .where((header) => !initialMap.containsKey(header))
              .toList(growable: false),
        );
        _isValidating = false;
      });
    } on Exception catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isValidating = false;
      });
    }
  }

  Future<void> _loadFile(String fileName, List<int> bytes) async {
    final ext = fileName.split('.').last.toLowerCase();
    setState(() {
      _fileName = fileName;
      _filePath = null;
      _fileBytes = bytes;
      _isStreaming = false;
      _format = ext;
      _isValidating = true;
      _errorMessage = null;
      _plan = null;
      _customMappings = {};
    });

    try {
      // Create job
      final job = _manager.createJob(
        datasetId: widget.delegate.datasetId,
        datasetLabel: widget.delegate.datasetLabel,
        fileName: fileName,
        bytes: bytes,
        format: ext,
        duplicatePolicy: _policy,
      );

      // Detect headers
      final adapter = _manager.registry.getImportAdapter(ext);
      final headers = await adapter.inspectHeaders(bytes);

      // Auto-map headers against schema
      final initialMap = <String, String>{};
      final schema = widget.delegate.importDefinition;
      for (final h in headers) {
        final targetId = schema.resolveTargetColumnId(h);
        if (targetId != null) {
          initialMap[h] = targetId;
        }
      }

      setState(() {
        _activeJob = job;
        _detectedHeaders = headers;
        _customMappings = initialMap;
      });

      await _revalidate();
    } on Exception catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isValidating = false;
      });
    }
  }

  Future<void> _revalidate() async {
    if (_activeJob == null) return;
    if (_isStreaming) {
      setState(() {
        _isValidating = false;
        final currentPlan = _plan;
        if (currentPlan != null) {
          _plan = ImportPlan(
            totalInspected: currentPlan.totalInspected,
            validRows: currentPlan.validRows,
            invalidRows: currentPlan.invalidRows,
            warnings: currentPlan.warnings,
            canCommit: _mappingIsValid,
            unmappedColumns: _detectedHeaders
                .where((header) => !_customMappings.containsKey(header))
                .toList(growable: false),
          );
        }
      });
      return;
    }
    if (_fileBytes == null) return;
    setState(() => _isValidating = true);

    try {
      final updatedDef = widget.delegate.importDefinition.copyWith(
        columnMappings: _customMappings,
      );

      final plan = await _manager.preparePlanForJob(
        _activeJob!.id,
        definition: updatedDef,
      );

      if (mounted) {
        setState(() {
          _plan = plan;
          _isValidating = false;
        });
      }
    } on Exception catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isValidating = false;
        });
      }
    }
  }

  void _onMappingChanged(String sourceHeader, String? targetColId) {
    setState(() {
      if (targetColId == null || targetColId.isEmpty) {
        _customMappings.remove(sourceHeader);
      } else {
        _customMappings[sourceHeader] = targetColId;
      }
    });
    _revalidate();
  }

  Future<void> _startImport() async {
    if (_activeJob == null || _plan == null || !_plan!.canCommit) return;

    final jobId = _activeJob!.id;
    if (_isStreaming &&
        _filePath != null &&
        widget.delegate is StreamingDocumentImportDelegate) {
      final streamingDelegate =
          widget.delegate as StreamingDocumentImportDelegate;
      final persistence = streamingDelegate.createStreamingPersistenceAdapter(
        duplicatePolicy: _policy,
        columnMappings: _customMappings,
        jobId: jobId,
      );
      final sourcePath = _filePath!;
      final format = _format!;
      final definition = widget.delegate.importDefinition.copyWith(
        columnMappings: Map<String, String>.of(_customMappings),
      );
      final registry = _manager.registry;
      unawaited(
        _manager.startStreamingJob(
          jobId,
          execute: (token) async => const StreamingImportPipeline().execute(
            source: FileStreamingImportSource(sourcePath),
            adapter: registry.getStreamingImportAdapter(format),
            definition: definition,
            duplicateTracker: await FileStreamingDuplicateTracker.create(),
            persistence: persistence,
            cancellationToken: token,
            onProgress: (progress) =>
                _manager.updateJobProgress(jobId, progress),
          ),
        ),
      );
    } else {
      unawaited(
        _manager.startJob(
          jobId,
          delegate: widget.delegate,
          precomputedPlan: _plan,
        ),
      );
    }

    // Release wizard's duplicate references as soon as execution is handed off.
    setState(() {
      _fileBytes = null;
      _plan = null;
    });

    // Background continuation
    widget.onContinueInBackground?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;

    return StreamBuilder<ImportJob>(
      stream: _manager.jobUpdates.where((j) => j.id == _activeJob?.id),
      builder: (context, snapshot) {
        final currentJob = snapshot.data ?? _activeJob;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dynamic schema & guidelines reference card
            ImportSchemaReferenceCard(
              definition: widget.delegate.importDefinition,
            ),
            const SizedBox(height: AppSpacing.md),

            // Settings & File selection Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.documentImportSelectFileHint,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Duplicate Policy Selection
                  Text(
                    l10n.documentImportDuplicatePolicyLabel,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.documentImportPolicySkip),
                        selected: _policy == DuplicatePolicy.skip,
                        onSelected: (_) {
                          setState(() => _policy = DuplicatePolicy.skip);
                        },
                      ),
                      ChoiceChip(
                        label: Text(l10n.documentImportPolicyUpdate),
                        selected: _policy == DuplicatePolicy.update,
                        onSelected: (_) {
                          setState(() => _policy = DuplicatePolicy.update);
                        },
                      ),
                      ChoiceChip(
                        label: Text(l10n.documentImportPolicyCreate),
                        selected: _policy == DuplicatePolicy.create,
                        onSelected: (_) {
                          setState(() => _policy = DuplicatePolicy.create);
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // File picker button & badges
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppButton(
                        label: l10n.documentImportSelectFile,
                        onPressed: _isValidating ? null : _pickFile,
                        variant: AppButtonVariant.primary,
                      ),
                      if (_fileName != null)
                        Chip(
                          avatar: const Icon(Icons.attach_file, size: 16),
                          label: Text(_fileName!),
                        ),
                      if (_format != null)
                        Chip(
                          backgroundColor: colorScheme.secondaryContainer,
                          label: Text(
                            _format!.toUpperCase(),
                            style: TextStyle(
                              color: colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      if (_fileName != null)
                        Chip(
                          avatar: Icon(
                            _isStreaming ? Icons.bolt : Icons.memory,
                            size: 16,
                            color: _isStreaming
                                ? context.semanticColors.warning
                                : colorScheme.primary,
                          ),
                          label: Text(
                            _isStreaming
                                ? l10n.documentImportStreamingWorkerLabel
                                : l10n.documentImportLegacyWorkerLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: colorScheme.onErrorContainer),
                ),
              ),
            ],

            // Column Mapping Section
            if (_detectedHeaders.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.documentImportColumnMappingTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ..._buildMappingRows(context),
                    ..._buildMappingWarnings(context),
                  ],
                ),
              ),
            ],

            // Validation Preview Section
            if (_isValidating) ...[
              const SizedBox(height: AppSpacing.md),
              const Center(child: CircularProgressIndicator()),
            ] else if (_plan != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.documentImportPreviewTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: context.semanticColors.success.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              l10n.documentImportValidRows(_plan!.validCount),
                              style: TextStyle(
                                color: context.semanticColors.success,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              l10n.documentImportInvalidRows(
                                _plan!.invalidCount,
                              ),
                              style: TextStyle(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_plan!.invalidCount > 0) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.documentImportErrorMessage(_plan!.invalidCount),
                        style: TextStyle(
                          color: colorScheme.error,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),

                    // Execution Controls
                    if (currentJob?.isActive == true) ...[
                      LinearProgressIndicator(
                        value: currentJob?.progressFraction,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              currentJob?.progress?.message ??
                                  l10n.documentImportBackgroundNotification(
                                    currentJob?.processedCount ?? 0,
                                    currentJob?.totalRows ?? 0,
                                  ),
                              style: textTheme.bodySmall,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              if (currentJob != null) {
                                _manager.cancelJob(currentJob.id);
                              }
                            },
                            child: Text(l10n.documentImportCancelButton),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: l10n.documentImportContinueBackground,
                        onPressed: widget.onContinueInBackground,
                        variant: AppButtonVariant.tonal,
                      ),
                    ] else ...[
                      AppButton(
                        label: l10n.documentImportCommitButton,
                        isLoading: _isValidating,
                        onPressed: _plan!.canCommit ? _startImport : null,
                        variant: AppButtonVariant.primary,
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Post-completion result card
            if (currentJob?.status == ImportJobStatus.completed &&
                currentJob?.report != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: context.semanticColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: context.semanticColors.success.withValues(
                      alpha: 0.4,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: context.semanticColors.success,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.documentImportSuccessMessage(
                          currentJob!.report!.importedCount,
                        ),
                        style: TextStyle(
                          color: context.semanticColors.success,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _buildMappingRows(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final schemaColumns = widget
        .delegate
        .importDefinition
        .targetDefinition
        .columns
        .where((c) => c.isImportable && !c.isHidden)
        .toList();

    return _detectedHeaders.map((header) {
      final currentTarget = _customMappings[header];

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Text(
                header,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.arrow_forward, size: 14),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              flex: 5,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: currentTarget,
                  hint: Text(
                    l10n.documentImportIgnoreColumn,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text(
                        l10n.documentImportIgnoreColumn,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    ...schemaColumns.map(
                      (col) {
                        final itemLabel =
                            '${col.label} ${col.isRequired ? '*' : ''}';
                        return DropdownMenuItem<String>(
                          value: col.id,
                          child: Text(
                            itemLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: col.isRequired
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  onChanged: (val) => _onMappingChanged(header, val),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  bool get _mappingIsValid {
    final columns = widget.delegate.importDefinition.targetDefinition.columns
        .where((column) => column.isImportable)
        .toList(growable: false);
    final targets = _customMappings.values.toList(growable: false);
    final requiredIds = columns
        .where((column) => column.isRequired)
        .map((column) => column.id);
    return targets.isNotEmpty &&
        targets.toSet().length == targets.length &&
        requiredIds.every(targets.contains);
  }

  List<Widget> _buildMappingWarnings(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final columns = widget.delegate.importDefinition.targetDefinition.columns
        .where((column) => column.isImportable)
        .toList(growable: false);
    final targets = _customMappings.values.toList(growable: false);
    final missingRequired = columns.where(
      (column) => column.isRequired && !targets.contains(column.id),
    );
    final duplicateTargets = targets
        .where((target) => targets.where((value) => value == target).length > 1)
        .toSet();
    final ignoredHeaders = _detectedHeaders
        .where((header) => !_customMappings.containsKey(header))
        .toList(growable: false);

    return [
      for (final column in missingRequired)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            l10n.documentImportRequiredMissingWarning(column.label),
            style: TextStyle(color: colorScheme.error, fontSize: 12),
          ),
        ),
      for (final targetId in duplicateTargets)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            l10n.documentImportDuplicateTargetWarning(
              columns.firstWhere((column) => column.id == targetId).label,
            ),
            style: TextStyle(color: colorScheme.error, fontSize: 12),
          ),
        ),
      if (ignoredHeaders.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            l10n.documentImportUnmappedColumns,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: ignoredHeaders
              .map((header) => Chip(label: Text(header)))
              .toList(growable: false),
        ),
      ],
    ];
  }
}
