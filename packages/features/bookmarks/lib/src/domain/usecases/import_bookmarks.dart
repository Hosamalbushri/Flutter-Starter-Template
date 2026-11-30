import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../services/bookmarks_import_delegate.dart';

/// Parameters for [ImportBookmarksUseCase].
class ImportBookmarksParams {
  const ImportBookmarksParams({
    required this.bytes,
    required this.format,
    this.duplicatePolicy = DuplicatePolicy.skip,
    this.cancellationToken,
    this.onProgress,
    this.registry,
  });

  final List<int> bytes;
  final String format;
  final DuplicatePolicy duplicatePolicy;
  final CancellationToken? cancellationToken;
  final DocumentProgressCallback? onProgress;
  final DocumentFormatRegistry? registry;
}

/// Orchestrates parsing, validating, and persisting Bookmarks from external document bytes.
@injectable
class ImportBookmarksUseCase
    extends UseCase<ImportBookmarksParams, ImportResultReport> {
  const ImportBookmarksUseCase(this._delegate, [this._entitlements]);

  final BookmarksImportDelegate _delegate;
  final EntitlementsReader? _entitlements;

  @override
  Future<Result<ImportResultReport>> call(ImportBookmarksParams param) async {
    try {
      final registry = param.registry ?? DocumentFormatRegistry.standard();
      final adapter = registry.getImportAdapter(param.format);

      final plan = await adapter.preparePlan(
        param.bytes,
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

      final entitlements = _entitlements;
      if (entitlements != null && plan.validCount > 0) {
        final guard = entitlements.guardQuota(
          QuotaKey.bookmarks,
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
          message: 'Saving bookmarks...',
        ),
      );
      final report = await _delegate.executeImport(
        validRows: plan.validRows,
        duplicatePolicy: param.duplicatePolicy,
        cancellationToken: param.cancellationToken,
      );
      if (report.createdIds.isNotEmpty) {
        entitlements?.adjustLocalUsage(
          QuotaKey.bookmarks,
          report.createdIds.length,
        );
      }
      param.onProgress?.call(
        DocumentProgress(
          phase: DocumentPhase.completed,
          current: plan.validCount,
          total: plan.validCount,
          message: 'Bookmarks import completed.',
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
}
