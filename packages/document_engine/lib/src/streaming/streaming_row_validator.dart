import '../import/import_definition.dart';
import '../import/import_validation.dart';
import '../model/document_row.dart';
import '../model/document_value.dart';
import 'streaming_import_models.dart';
import 'streaming_import_staging.dart';

class StreamingRowValidation {
  const StreamingRowValidation({
    required this.row,
    required this.issues,
    required this.isDuplicate,
  });

  final DocumentRow? row;
  final List<CellValidationIssue> issues;
  final bool isDuplicate;
  bool get isValid => row != null;
}

/// Stateful single-row validator with an external duplicate index.
class StreamingRowValidator {
  StreamingRowValidator({
    required this.definition,
    required this.duplicateTracker,
    this.duplicateKeyNormalizer,
  });

  final ImportDefinition definition;
  final StreamingDuplicateTracker duplicateTracker;
  final StreamingDuplicateKeyNormalizer? duplicateKeyNormalizer;
  final Map<String, String?> _headerCache = {};
  final Set<String> _unmappedColumns = {};
  int _validIndex = 0;

  List<String> get unmappedColumns => List.unmodifiable(_unmappedColumns);

  StreamingRowValidation validate(RawImportRow rawRow) {
    definition.validateRecordSize(
      rawRow.values.entries.fold<int>(
        0,
        (size, entry) =>
            size + entry.key.length + (entry.value?.toString().length ?? 0),
      ),
    );
    final issues = <CellValidationIssue>[];
    final parsedCells = <String, DocumentValue>{};
    final pendingUniqueValues = <String, String>{};
    final resolvedRaw = <String, Object?>{};

    for (final entry in rawRow.values.entries) {
      final targetId = _headerCache.putIfAbsent(
        entry.key,
        () => definition.resolveTargetColumnId(entry.key),
      );
      if (targetId != null) {
        if (resolvedRaw.containsKey(targetId)) {
          issues.add(
            CellValidationIssue(
              rowNumber: rawRow.rowNumber,
              columnId: targetId,
              sourceHeader: entry.key,
              severity: ValidationSeverity.error,
              code: ValidationErrorCode.mappingConflict,
              message: 'Multiple source columns map to the same field.',
              rawValue: entry.value,
            ),
          );
        } else {
          resolvedRaw[targetId] = entry.value;
        }
      } else {
        _unmappedColumns.add(entry.key);
      }
    }

    for (final column in definition.targetDefinition.columns) {
      if (!column.isImportable) continue;
      var rawValue = resolvedRaw[column.id];
      if (rawValue == null || rawValue is String && rawValue.trim().isEmpty) {
        rawValue = column.defaultValue;
      }
      final missing =
          rawValue == null || (rawValue is String && rawValue.trim().isEmpty);
      if (column.isRequired && missing) {
        issues.add(
          CellValidationIssue(
            rowNumber: rawRow.rowNumber,
            columnId: column.id,
            severity: ValidationSeverity.error,
            code: ValidationErrorCode.missingRequired,
            message: 'Field "${column.label}" is required.',
            rawValue: rawValue,
          ),
        );
        continue;
      }

      if (missing) {
        parsedCells[column.id] = NullDocumentValue(column.type);
        continue;
      }

      try {
        final value = definition.parseValue(column, rawValue);
        final validationError = column.validator?.call(value);
        if (validationError != null) {
          issues.add(
            CellValidationIssue(
              rowNumber: rawRow.rowNumber,
              columnId: column.id,
              severity: ValidationSeverity.error,
              code: ValidationErrorCode.customRuleFailed,
              message: validationError,
              rawValue: rawValue,
            ),
          );
          continue;
        }
        parsedCells[column.id] = value;
        if (column.isUnique && !value.isNull) {
          pendingUniqueValues[column.id] =
              duplicateKeyNormalizer?.call(column.id, value) ??
              (value.raw is String
                  ? (value.raw! as String).trim()
                  : value.displayValue);
        }
      } on FormatException catch (error) {
        issues.add(
          CellValidationIssue(
            rowNumber: rawRow.rowNumber,
            columnId: column.id,
            severity: ValidationSeverity.error,
            code: ValidationErrorCode.invalidType,
            message: error.message,
            rawValue: rawValue,
          ),
        );
      }
    }

    if (issues.isNotEmpty) {
      return StreamingRowValidation(
        row: null,
        issues: issues,
        isDuplicate: false,
      );
    }

    for (final entry in pendingUniqueValues.entries) {
      if (duplicateTracker.contains(entry.key, entry.value)) {
        issues.add(
          CellValidationIssue(
            rowNumber: rawRow.rowNumber,
            columnId: entry.key,
            severity: ValidationSeverity.error,
            code: ValidationErrorCode.duplicateValue,
            message: 'Duplicate value inside the import.',
            rawValue: entry.value,
          ),
        );
      }
    }
    if (issues.isNotEmpty) {
      return StreamingRowValidation(
        row: null,
        issues: issues,
        isDuplicate: true,
      );
    }
    for (final entry in pendingUniqueValues.entries) {
      duplicateTracker.add(entry.key, entry.value);
    }

    return StreamingRowValidation(
      row: DocumentRow(index: _validIndex++, cells: parsedCells),
      issues: const [],
      isDuplicate: false,
    );
  }
}
