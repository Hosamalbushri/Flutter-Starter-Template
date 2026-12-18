import 'package:document_engine/document_engine.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../repositories/stock_count_repository.dart';
import 'stock_count_import_definition.dart';
import 'stock_count_import_row_mapper.dart';

/// Imports validated [DocumentRow]s (SKUs, barcodes, 3-tier book quantities,
/// and pack conversion factors) into a stock count session.
@lazySingleton
class StockCountImportDelegate implements DocumentImportDelegate {
  StockCountImportDelegate(this._repository);

  final StockCountRepository _repository;

  /// Active target session ID set by the UI before launching the import flow.
  String? targetSessionId;

  bool _isImporting = false;

  @override
  String get datasetId => 'stock_count_items';

  @override
  String get datasetLabel => 'Stock Count Items';

  @override
  ImportDefinition get importDefinition => createStockCountImportDefinition();

  @override
  Future<ImportResultReport> executeImport({
    required List<DocumentRow> validRows,
    required DuplicatePolicy duplicatePolicy,
    CancellationToken? cancellationToken,
  }) async {
    if (_isImporting) {
      throw StateError('An import is already in progress.');
    }
    final sessionId = targetSessionId;
    if (sessionId == null || sessionId.isEmpty) {
      throw StateError('No target stock count session selected for import.');
    }

    _isImporting = true;
    try {
      final existingSkus = <String>{};
      final existingBarcodes = <String>{};
      if (duplicatePolicy == DuplicatePolicy.skip) {
        final existingItems = await _repository.listItems(sessionId);
        for (final item in existingItems) {
          final sku = item.sku.trim().toLowerCase();
          final barcode = item.barcode.trim().toLowerCase();
          if (sku.isNotEmpty) existingSkus.add(sku);
          if (barcode.isNotEmpty) existingBarcodes.add(barcode);
        }
      }

      final inputs = <StockCountItemInput>[];
      var invalidCount = 0;
      var duplicateCount = 0;

      for (final row in validRows) {
        if (cancellationToken?.isCancelled ?? false) {
          throw StateError('Import cancelled by user.');
        }
        final input = StockCountImportRowMapper.toItemInput(
          row,
          sessionId: sessionId,
        );
        if (input == null) {
          invalidCount++;
          continue;
        }

        if (duplicatePolicy == DuplicatePolicy.skip) {
          final skuKey = input.sku.toLowerCase();
          final barKey = input.barcode.toLowerCase();
          if (existingSkus.contains(skuKey) ||
              existingBarcodes.contains(barKey)) {
            duplicateCount++;
            continue;
          }
          existingSkus.add(skuKey);
          existingBarcodes.add(barKey);
        }

        inputs.add(input);
      }

      final count = await _repository.importItems(
        sessionId: sessionId,
        items: inputs,
      );

      final isBlindPackage =
          validRows.isNotEmpty &&
          !validRows.any(
            (r) =>
                !r['expected_main_qty'].isNull ||
                !r['expected_sub_qty'].isNull ||
                !r['expected_analytical_qty'].isNull,
          );
      if (isBlindPackage && count > 0) {
        await _repository.setSessionBlindMode(
          sessionId: sessionId,
          isBlindCount: true,
        );
      }

      return ImportResultReport(
        totalRead: validRows.length,
        validCount: inputs.length,
        invalidCount: invalidCount,
        duplicateCount: duplicateCount,
        importedCount: count,
        failedCount: 0,
      );
    } finally {
      _isImporting = false;
      targetSessionId = null;
    }
  }
}
