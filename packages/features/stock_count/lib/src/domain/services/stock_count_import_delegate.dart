import 'package:document_engine/document_engine.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_item.dart';
import '../repositories/stock_count_repository.dart';
import 'stock_count_import_definition.dart';

/// Imports validated [DocumentRow]s (SKUs, barcodes, 3-tier book quantities,
/// and pack conversion factors) into a stock count session.
@lazySingleton
class StockCountImportDelegate implements DocumentImportDelegate {
  StockCountImportDelegate(this._repository);

  final StockCountRepository _repository;

  /// Active target session ID set by the UI before launching the import flow.
  String? targetSessionId;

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
    final sessionId = targetSessionId;
    if (sessionId == null || sessionId.isEmpty) {
      throw StateError('No target stock count session selected for import.');
    }

    final inputs = <StockCountItemInput>[];
    for (final row in validRows) {
      if (cancellationToken?.isCancelled ?? false) {
        throw StateError('Import cancelled by user.');
      }
      final sku = row.cells['sku']?.displayValue.trim() ?? '';
      final barcode = row.cells['barcode']?.displayValue.trim() ?? '';
      final name = row.cells['name']?.displayValue.trim() ?? '';
      final unit = row.cells['unit']?.displayValue.trim() ?? 'pcs';

      final subFactor = _parsePositiveInt(
        row.cells['sub_unit_factor']?.displayValue,
        fallback: 1,
      );
      final analyticalFactor = _parsePositiveInt(
        row.cells['analytical_unit_factor']?.displayValue,
        fallback: 1,
      );
      final mainQty = _parseNonNegativeInt(
        row.cells['expected_main_qty']?.displayValue,
      );
      final subQty = _parseNonNegativeInt(
        row.cells['expected_sub_qty']?.displayValue,
      );
      final analyticalQty = _parseNonNegativeInt(
        row.cells['expected_analytical_qty']?.displayValue,
      );

      if (sku.isEmpty && barcode.isEmpty) continue;

      inputs.add(
        StockCountItemInput(
          sessionId: sessionId,
          sku: sku.isNotEmpty ? sku : barcode,
          barcode: barcode.isNotEmpty ? barcode : sku,
          name: name.isNotEmpty ? name : sku,
          unit: unit.isEmpty ? 'pcs' : unit,
          subUnitFactor: subFactor,
          analyticalUnitFactor: analyticalFactor,
          expectedMainQty: mainQty,
          expectedSubQty: subQty,
          expectedAnalyticalQty: analyticalQty,
        ),
      );
    }

    final count = await _repository.importItems(
      sessionId: sessionId,
      items: inputs,
    );

    return ImportResultReport(
      totalRead: validRows.length,
      validCount: inputs.length,
      invalidCount: 0,
      duplicateCount: 0,
      importedCount: count,
      failedCount: validRows.length - count,
    );
  }

  int _parsePositiveInt(String? raw, {required int fallback}) {
    final parsed = double.tryParse(raw?.trim() ?? '')?.round();
    if (parsed == null || parsed < 1) return fallback;
    return parsed;
  }

  int _parseNonNegativeInt(String? raw) {
    final parsed = double.tryParse(raw?.trim() ?? '')?.round();
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }
}
