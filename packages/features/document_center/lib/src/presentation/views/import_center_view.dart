import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';

import '../bloc/document_center_cubit.dart';
import '../bloc/document_center_state.dart';
import '../widgets/guided_import_wizard.dart';
import '../widgets/import_operations_center.dart';
import '../widgets/import_schema_reference_card.dart';

/// Tab view for importing CSV, XLSX, and JSON files with validation and preview.
class ImportCenterView extends StatelessWidget {
  const ImportCenterView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<DocumentCenterCubit>();

    return BlocBuilder<DocumentCenterCubit, DocumentCenterState>(
      builder: (context, state) {
        final selectedDelegate = cubit.registry.getImportDelegate(
          state.selectedImportDataset,
        );
        final streamingDelegate =
            selectedDelegate is StreamingDocumentImportDelegate
            ? selectedDelegate
            : null;
        return SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Real-time Background Operations Center
              const ImportOperationsCenter(),
              const SizedBox(height: AppSpacing.sm),

              // Unified Dataset Selector Card
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.documentCenterTabImport,
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.documentImportDatasetLabel,
                      style: context.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        ...cubit.registry.supportedImportDelegates.map((d) {
                          final isSelected =
                              state.selectedImportDataset == d.datasetId;
                          return ChoiceChip(
                            label: Text(d.datasetLabel),
                            selected: isSelected,
                            onSelected: (_) =>
                                cubit.setImportDataset(d.datasetId),
                          );
                        }),
                        ChoiceChip(
                          label: Text(l10n.documentImportDemoSales),
                          selected:
                              state.selectedImportDataset == 'sales_target',
                          onSelected: (_) =>
                              cubit.setImportDataset('sales_target'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              if (streamingDelegate != null)
                GuidedImportWizard(
                  key: ValueKey('inline-wizard-${streamingDelegate.datasetId}'),
                  delegate: streamingDelegate,
                )
              else ...[
                ImportSchemaReferenceCard(
                  definition: cubit.activeImportDefinition,
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.documentImportSelectFileHint,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Duplicate Policy Selection
                      Text(
                        l10n.documentImportDuplicatePolicyLabel,
                        style: context.textTheme.labelMedium?.copyWith(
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
                            selected:
                                state.selectedDuplicatePolicy ==
                                DuplicatePolicy.skip,
                            onSelected: (_) =>
                                cubit.setDuplicatePolicy(DuplicatePolicy.skip),
                          ),
                          ChoiceChip(
                            label: Text(l10n.documentImportPolicyUpdate),
                            selected:
                                state.selectedDuplicatePolicy ==
                                DuplicatePolicy.update,
                            onSelected: (_) => cubit.setDuplicatePolicy(
                              DuplicatePolicy.update,
                            ),
                          ),
                          ChoiceChip(
                            label: Text(l10n.documentImportPolicyCreate),
                            selected:
                                state.selectedDuplicatePolicy ==
                                DuplicatePolicy.create,
                            onSelected: (_) => cubit.setDuplicatePolicy(
                              DuplicatePolicy.create,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          AppButton(
                            label: l10n.documentImportSelectFile,
                            onPressed: cubit.pickFile,
                            variant: AppButtonVariant.primary,
                          ),
                          if (state.selectedFileName != null)
                            Chip(
                              avatar: const Icon(Icons.attach_file, size: 18),
                              label: Text(state.selectedFileName!),
                            ),
                          if (state.detectedFormat != null)
                            Chip(
                              backgroundColor:
                                  context.colorScheme.secondaryContainer,
                              label: Text(
                                state.detectedFormat!.toUpperCase(),
                                style: TextStyle(
                                  color:
                                      context.colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                if (state.isImporting) ...[
                  LinearProgressIndicator(
                    value: state.importProgress?.fraction,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _localizedProgress(l10n, state.importProgress),
                        ),
                      ),
                      TextButton(
                        onPressed: cubit.cancelImport,
                        child: Text(l10n.commonCancel),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Validation Error
                if (state.importFailure != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: context.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text(
                      _localizedFailure(l10n, state.importFailure!),
                      style: TextStyle(
                        color: context.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Commit Success Banner
                if (state.committedCount != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: context.semanticColors.success.withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.md),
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
                              state.committedCount!,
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
                  const SizedBox(height: AppSpacing.md),
                ],

                // Detailed Report Breakdown
                if (state.importResultReport != null) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.documentImportSummaryTitle,
                          style: context.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Text(
                              l10n.documentImportCreatedCount(
                                state.importResultReport!.createdCount,
                              ),
                              style: TextStyle(
                                color: context.semanticColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.documentImportUpdatedCount(
                                state.importResultReport!.updatedCount,
                              ),
                              style: TextStyle(
                                color: context.semanticColors.info,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.documentImportSkippedCount(
                                state.importResultReport!.skippedCount,
                              ),
                              style: TextStyle(
                                color: context.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (state.importResultReport!.failedCount > 0)
                              Text(
                                l10n.documentImportFailedCount(
                                  state.importResultReport!.failedCount,
                                ),
                                style: TextStyle(
                                  color: context.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Validation Preview & Actions
                if (state.importPlan != null) ...[
                  AppCard(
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
                              child: Container(
                                padding: const EdgeInsets.all(AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: context.semanticColors.success
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                ),
                                child: Text(
                                  l10n.documentImportValidRows(
                                    state.importPlan!.validCount,
                                  ),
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
                                  color: context.colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                ),
                                child: Text(
                                  l10n.documentImportInvalidRows(
                                    state.importPlan!.invalidCount,
                                  ),
                                  style: TextStyle(
                                    color: context.colorScheme.onErrorContainer,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (state.importPlan!.invalidCount > 0) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            l10n.documentImportErrorMessage(
                              state.importPlan!.invalidCount,
                            ),
                            style: TextStyle(
                              color: context.colorScheme.error,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        if (state.importPlan!.unmappedColumns.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            l10n.documentImportUnmappedColumns,
                            style: TextStyle(
                              color: context.colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: state.importPlan!.unmappedColumns
                                .map((header) => Chip(label: Text(header)))
                                .toList(growable: false),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: l10n.documentImportCommitButton,
                          isLoading: state.isImporting,
                          onPressed: state.importPlan!.canCommit
                              ? cubit.commitCurrentImport
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

String _localizedProgress(
  AppLocalizations l10n,
  DocumentProgress? progress,
) {
  if (progress == null) return '';
  return switch (progress.phase) {
    DocumentPhase.reading => l10n.documentProgressReading,
    DocumentPhase.parsing => l10n.documentProgressParsing,
    DocumentPhase.validating => l10n.documentProgressValidating(
      progress.current,
      progress.total ?? progress.current,
    ),
    DocumentPhase.committing => l10n.documentProgressCommitting,
    _ => l10n.documentProgressParsing,
  };
}

String _localizedFailure(
  AppLocalizations l10n,
  DocumentCenterFailure failure,
) => switch (failure) {
  DocumentCenterFailure.fileRead => l10n.documentFileReadFailure,
  DocumentCenterFailure.importValidation =>
    l10n.documentImportValidationFailure,
  DocumentCenterFailure.importCommit => l10n.documentImportCommitFailure,
  DocumentCenterFailure.export => l10n.documentExportFailure,
  DocumentCenterFailure.save => l10n.documentSaveFailure,
};
