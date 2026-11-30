import 'package:meta/meta.dart';

import '../failure/document_failure.dart';
import '../model/document_row.dart';
import '../model/document_value.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import 'import_definition.dart';
import 'import_plan.dart';
import 'import_validation.dart';

/// Shared tabular processor that maps and validates raw rows into an [ImportPlan].
@immutable
class TableImportProcessor {
  const TableImportProcessor();

  /// Processes raw rows (represented as maps of source header/key to raw value)
  /// against an [ImportDefinition].
  ImportPlan processRows({
    required List<Map<String, Object?>> rawRows,
    required ImportDefinition definition,
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) {
    cancellationToken?.throwIfCancelled();

    final targetDef = definition.targetDefinition;
    final maxRows = definition.maxRows;
    if (maxRows != null && rawRows.length > maxRows) {
      throw DocumentValidationFailure(
        'Document contains more than $maxRows rows.',
      );
    }
    final totalToProcess = rawRows.length;

    final validRows = <DocumentRow>[];
    final invalidRows = <RowValidationResult>[];
    final allWarnings = <CellValidationIssue>[];
    final unmappedColumns = <String>{};
    final uniqueValues = <String, Set<Object?>>{
      for (final column in targetDef.columns)
        if (column.isImportable && column.isUnique) column.id: <Object?>{},
    };

    // Pre-build a map from source header to resolved target column id.
    final headerCache = <String, String?>{};

    for (var i = 0; i < totalToProcess; i++) {
      if (i % 50 == 0) {
        cancellationToken?.throwIfCancelled();
        onProgress?.call(
          DocumentProgress(
            phase: DocumentPhase.validating,
            current: i,
            total: totalToProcess,
            message: 'Validating row ${i + 1} of $totalToProcess...',
          ),
        );
      }

      final rawMap = rawRows[i];
      definition.validateRecordSize(
        rawMap.entries.fold<int>(
          0,
          (size, entry) =>
              size + entry.key.length + (entry.value?.toString().length ?? 0),
        ),
      );
      final rowNumber = i + 1 + definition.skipHeaderRows;
      final issues = <CellValidationIssue>[];
      final parsedCells = <String, DocumentValue>{};
      final rowUniqueValues = <String, Object?>{};

      // Map raw entries to target columns
      final resolvedRaw = <String, Object?>{};
      for (final entry in rawMap.entries) {
        final srcHeader = entry.key;
        final targetColId = headerCache.putIfAbsent(
          srcHeader,
          () => definition.resolveTargetColumnId(srcHeader),
        );
        if (targetColId != null) {
          if (resolvedRaw.containsKey(targetColId)) {
            issues.add(
              CellValidationIssue(
                rowNumber: rowNumber,
                columnId: targetColId,
                sourceHeader: srcHeader,
                severity: ValidationSeverity.error,
                code: ValidationErrorCode.mappingConflict,
                message: 'Multiple source columns map to the same field.',
                rawValue: entry.value,
              ),
            );
          } else {
            resolvedRaw[targetColId] = entry.value;
          }
        } else {
          unmappedColumns.add(srcHeader);
        }
      }

      // Validate each target column in schema
      for (final col in targetDef.columns) {
        // Computed and internal fields are never accepted from an external
        // document, even when a source header or explicit mapping names them.
        if (!col.isImportable) continue;
        var rawVal = resolvedRaw[col.id];
        if (rawVal == null || rawVal is String && rawVal.trim().isEmpty) {
          rawVal = col.defaultValue;
        }

        // Check required
        if (col.isRequired) {
          final isMissing =
              rawVal == null || (rawVal is String && rawVal.trim().isEmpty);
          if (isMissing) {
            issues.add(
              CellValidationIssue(
                rowNumber: rowNumber,
                columnId: col.id,
                severity: ValidationSeverity.error,
                code: ValidationErrorCode.missingRequired,
                message:
                    'Field "${col.label}" is required and cannot be empty.',
                rawValue: rawVal,
              ),
            );
            continue;
          }
        }

        // Parse and validate type
        if (rawVal != null) {
          try {
            final docVal = definition.parseValue(col, rawVal);
            if (col.isRequired && docVal.isNull) {
              issues.add(
                CellValidationIssue(
                  rowNumber: rowNumber,
                  columnId: col.id,
                  severity: ValidationSeverity.error,
                  code: ValidationErrorCode.missingRequired,
                  message:
                      'Field "${col.label}" is required and cannot be empty.',
                  rawValue: rawVal,
                ),
              );
              continue;
            }

            // Custom validator
            if (col.validator != null) {
              final validatorErr = col.validator!(docVal);
              if (validatorErr != null) {
                issues.add(
                  CellValidationIssue(
                    rowNumber: rowNumber,
                    columnId: col.id,
                    severity: ValidationSeverity.error,
                    code: ValidationErrorCode.customRuleFailed,
                    message: validatorErr,
                    rawValue: rawVal,
                  ),
                );
                continue;
              }
            }

            final seenValues = uniqueValues[col.id];
            final canonicalValue = docVal.raw is String
                ? (docVal.raw! as String).trim()
                : docVal.raw;
            if (!docVal.isNull &&
                seenValues != null &&
                seenValues.contains(canonicalValue)) {
              issues.add(
                CellValidationIssue(
                  rowNumber: rowNumber,
                  columnId: col.id,
                  severity: ValidationSeverity.error,
                  code: ValidationErrorCode.duplicateValue,
                  message:
                      'Field "${col.label}" must be unique within the import.',
                  rawValue: rawVal,
                ),
              );
              continue;
            }
            if (!docVal.isNull && seenValues != null) {
              rowUniqueValues[col.id] = canonicalValue;
            }

            parsedCells[col.id] = docVal;
          } on FormatException catch (e) {
            issues.add(
              CellValidationIssue(
                rowNumber: rowNumber,
                columnId: col.id,
                severity: ValidationSeverity.error,
                code: ValidationErrorCode.invalidType,
                message: e.message,
                rawValue: rawVal,
              ),
            );
          } on Exception catch (e) {
            issues.add(
              CellValidationIssue(
                rowNumber: rowNumber,
                columnId: col.id,
                severity: ValidationSeverity.error,
                code: ValidationErrorCode.invalidType,
                message: e.toString(),
                rawValue: rawVal,
              ),
            );
          }
        } else {
          parsedCells[col.id] = NullDocumentValue(col.type);
        }
      }

      final hasErrors = issues.any(
        (iss) => iss.severity == ValidationSeverity.error,
      );
      if (hasErrors) {
        invalidRows.add(
          RowValidationResult(
            rowNumber: rowNumber,
            issues: List.unmodifiable(issues),
          ),
        );
      } else {
        for (final entry in rowUniqueValues.entries) {
          uniqueValues[entry.key]!.add(entry.value);
        }
        final row = DocumentRow(
          index: validRows.length,
          cells: parsedCells,
        );
        validRows.add(row);
      }

      // Collect warnings
      final rowWarnings = issues.where(
        (iss) => iss.severity == ValidationSeverity.warning,
      );
      allWarnings.addAll(rowWarnings);
    }

    final canCommit =
        validRows.isNotEmpty &&
        (definition.allowPartial || invalidRows.isEmpty);

    return ImportPlan(
      totalInspected: totalToProcess,
      validRows: List.unmodifiable(validRows),
      invalidRows: List.unmodifiable(invalidRows),
      warnings: List.unmodifiable(allWarnings),
      canCommit: canCommit,
      unmappedColumns: List.unmodifiable(unmappedColumns),
    );
  }
}
