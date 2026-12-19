import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../services/collections_import_delegate.dart';
import '../services/collections_streaming_persistence_adapter.dart';

/// Parameters for [ImportCollectionsUseCase].
class ImportCollectionsParams {
  const ImportCollectionsParams({
    this.bytes,
    this.filePath,
    required this.format,
    this.duplicatePolicy = DuplicatePolicy.skip,
    this.cancellationToken,
    this.onProgress,
    this.registry,
  }) : assert(
         bytes != null || filePath != null,
         'Either bytes or filePath must be provided.',
       );

  final List<int>? bytes;
  final String? filePath;
  final String format;
  final DuplicatePolicy duplicatePolicy;
  final CancellationToken? cancellationToken;
  final DocumentProgressCallback? onProgress;
  final DocumentFormatRegistry? registry;
}

/// Orchestrates parsing, validating, and persisting Collections from external document bytes.
@injectable
class ImportCollectionsUseCase
    extends UseCase<ImportCollectionsParams, ImportResultReport> {
  const ImportCollectionsUseCase(this._delegate, [this._entitlements]);

  final CollectionsImportDelegate _delegate;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<ImportResultReport>> call(ImportCollectionsParams param) async {
    try {
      final registry = param.registry ?? DocumentFormatRegistry.standard();
      final entitlements = _entitlements;

      final filePath = param.filePath;
      if (filePath != null &&
          (param.format == 'csv' || param.format == 'json')) {
        return _executeStreamingImport(
          filePath: filePath,
          param: param,
          registry: registry,
          entitlements: entitlements,
        );
      }

      final bytes = param.bytes;
      if (bytes == null) {
        return const Err(
          ValidationFailure('Import bytes are required for this format.'),
        );
      }

      final adapter = registry.getImportAdapter(param.format);

      final plan = await adapter.preparePlan(
        bytes,
        _delegate.importDefinition,
        cancellationToken: param.cancellationToken,
        onProgress: param.onProgress,
      );

      final invalidErrors = plan.invalidRows
          .expand(
            (r) => r.issues.map((i) => 'Row ${r.rowNumber}: ${i.message}'),
          )
          .toList();

      if (!plan.canCommit && plan.validRows.isEmpty) {
        return Ok(
          ImportResultReport(
            totalRead: plan.totalInspected,
            validCount: plan.validCount,
            invalidCount: plan.invalidCount,
            duplicateCount: 0,
            importedCount: 0,
            failedCount: plan.invalidCount,
            errors: invalidErrors,
            warnings: plan.warnings.map((w) => w.message).toList(),
          ),
        );
      }

      if (entitlements != null && plan.validCount > 0) {
        final guard = entitlements.guardQuota(
          QuotaKey.collections,
          amount: plan.validCount,
        );
        if (guard case Err<void>(:final failure)) {
          return Err(failure);
        }
      }

      param.onProgress?.call(
        DocumentProgress(
          phase: DocumentPhase.committing,
          current: 0,
          total: plan.validCount,
          message: 'Saving collections...',
        ),
      );
      final report = await _delegate.executeImport(
        validRows: plan.validRows,
        duplicatePolicy: param.duplicatePolicy,
        cancellationToken: param.cancellationToken,
      );
      if (report.createdIds.isNotEmpty) {
        entitlements?.adjustLocalUsage(
          QuotaKey.collections,
          report.createdIds.length,
        );
      }
      param.onProgress?.call(
        DocumentProgress(
          phase: DocumentPhase.completed,
          current: plan.validCount,
          total: plan.validCount,
          message: 'Collections import completed.',
        ),
      );

      return Ok(
        ImportResultReport(
          totalRead: plan.totalInspected,
          validCount: plan.validCount,
          invalidCount: plan.invalidCount,
          duplicateCount: report.duplicateCount,
          importedCount: report.importedCount,
          failedCount: report.failedCount + plan.invalidCount,
          errors: [...invalidErrors, ...report.errors],
          warnings: [
            ...plan.warnings.map((w) => w.message),
            ...report.warnings,
          ],
          createdIds: report.createdIds,
          updatedIds: report.updatedIds,
          skippedIds: report.skippedIds,
        ),
      );
    } on Object catch (error) {
      return Err(UnknownFailure(error.toString()));
    }
  }

  Future<Result<ImportResultReport>> _executeStreamingImport({
    required String filePath,
    required ImportCollectionsParams param,
    required DocumentFormatRegistry registry,
    required EntitlementsReader? entitlements,
  }) async {
    int? maxNewCreates;
    QuotaStatus? quotaStatus;
    if (entitlements != null) {
      final guard = entitlements.guardQuota(QuotaKey.collections);
      if (guard case Err<void>(:final failure)) {
        return Err(failure);
      }
      quotaStatus = entitlements.quotaFor(QuotaKey.collections);
      maxNewCreates = quotaStatus.isUnlimited ? null : quotaStatus.remaining;
    }

    final persistence =
        _delegate.createStreamingPersistenceAdapter(
              duplicatePolicy: param.duplicatePolicy,
              maxNewCreates: maxNewCreates,
            )
            as CollectionsStreamingPersistenceAdapter;
    try {
      final streamResult = await const StreamingImportPipeline().execute(
        source: FileStreamingImportSource(filePath),
        adapter: registry.getStreamingImportAdapter(param.format),
        definition: _delegate.importDefinition,
        duplicateTracker: await FileStreamingDuplicateTracker.create(),
        persistence: persistence,
        cancellationToken: param.cancellationToken,
        onProgress: param.onProgress,
      );
      if (persistence.createdIds.isNotEmpty) {
        entitlements?.adjustLocalUsage(
          QuotaKey.collections,
          persistence.createdIds.length,
        );
      }
      return Ok(
        ImportResultReport(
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
        ),
      );
    } on DocumentPersistenceFailure catch (error) {
      if (quotaStatus != null && error.message.startsWith('Quota exceeded:')) {
        return Err(
          QuotaExceededFailure(
            quotaKey: QuotaKey.collections.id,
            limit: quotaStatus.limit,
            used: quotaStatus.used,
          ),
        );
      }
      return Err(UnknownFailure(error.message));
    }
  }
}
