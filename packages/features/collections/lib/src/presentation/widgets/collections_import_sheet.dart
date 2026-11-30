import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/services/collections_import_delegate.dart';
import '../../domain/services/collections_streaming_persistence_adapter.dart';
import '../../domain/usecases/import_collections.dart';
import '../../locator.dart';

/// Full-screen import workflow for Collections delegating to
/// [UnifiedImportScreen].
class CollectionsImportSheet extends StatelessWidget {
  const CollectionsImportSheet({
    super.key,
    this.onImportCompleted,
    this.initialBytes,
    this.initialFileName,
  });

  /// Callback invoked after an import is committed successfully.
  final VoidCallback? onImportCompleted;

  /// Optional pre-loaded bytes for automated testing or headless triggers.
  final List<int>? initialBytes;

  /// Optional pre-loaded file name.
  final String? initialFileName;

  /// Opens the unified full-screen import page on the root navigator.
  static Future<void> show(
    BuildContext context, {
    VoidCallback? onImportCompleted,
  }) {
    return UnifiedImportHelper.openImport(
      context,
      config: _buildConfig(
        context,
        onImportCompleted: onImportCompleted,
      ),
    );
  }

  static UnifiedImportConfig _buildConfig(
    BuildContext context, {
    VoidCallback? onImportCompleted,
    List<int>? initialBytes,
    String? initialFileName,
  }) {
    final delegate = getIt<CollectionsImportDelegate>();
    final registry = DocumentFormatRegistry.standard();

    return UnifiedImportConfig(
      title: context.l10n.collectionsImportAction,
      importDefinition: delegate.importDefinition,
      initialBytes: initialBytes,
      initialFileName: initialFileName,
      onImportCompleted: onImportCompleted,
      showQuotaBanner: false,
      onCommitImport:
          ({
            required bytes,
            required filePath,
            required format,
            required duplicatePolicy,
            required cancellationToken,
            required onProgress,
          }) async {
            if (filePath != null && (format == 'csv' || format == 'json')) {
              final persistence =
                  delegate.createStreamingPersistenceAdapter(
                        duplicatePolicy: duplicatePolicy,
                      )
                      as CollectionsStreamingPersistenceAdapter;
              final streamResult = await const StreamingImportPipeline()
                  .execute(
                    source: FileStreamingImportSource(filePath),
                    adapter: registry.getStreamingImportAdapter(format),
                    definition: delegate.importDefinition,
                    duplicateTracker:
                        await FileStreamingDuplicateTracker.create(),
                    persistence: persistence,
                    cancellationToken: cancellationToken,
                    onProgress: onProgress,
                  );
              return ImportResultReport(
                totalRead: streamResult.totalRows,
                validCount: streamResult.validCount,
                invalidCount: streamResult.invalidCount,
                duplicateCount: streamResult.duplicateCount,
                importedCount: streamResult.persistedCount,
                failedCount: streamResult.invalidCount,
                createdIds: persistence.createdIds,
                updatedIds: persistence.updatedIds,
                skippedIds: persistence.skippedIds,
                errors: streamResult.issues.map((i) => i.message).toList(),
              );
            }

            final useCase = getIt<ImportCollectionsUseCase>();
            final result = await useCase(
              ImportCollectionsParams(
                bytes: bytes!,
                format: format,
                duplicatePolicy: duplicatePolicy,
                registry: registry,
                cancellationToken: cancellationToken,
                onProgress: onProgress,
              ),
            );
            return switch (result) {
              Ok(value: final report) => report,
              Err(:final failure) => throw Exception(failure.message),
            };
          },
    );
  }

  @override
  Widget build(BuildContext context) {
    return UnifiedImportScreen(
      config: _buildConfig(
        context,
        onImportCompleted: onImportCompleted,
        initialBytes: initialBytes,
        initialFileName: initialFileName,
      ),
    );
  }
}
