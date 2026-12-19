import 'package:document_engine/document_engine.dart';

import '../entities/stock_count_item.dart';

/// Shared mapper converting validated [DocumentRow]s into [StockCountItemInput]s.
abstract final class StockCountImportRowMapper {
  /// Returns `null` when both `sku` and `barcode` are empty.
  static StockCountItemInput? toItemInput(
    DocumentRow row, {
    required String sessionId,
  }) {
    final sku = row.cells['sku']?.displayValue.trim() ?? '';
    final barcode = row.cells['barcode']?.displayValue.trim() ?? '';
    if (sku.isEmpty && barcode.isEmpty) return null;

    final resolvedSku = sku.isNotEmpty ? sku : barcode;
    final resolvedBarcode = barcode.isNotEmpty ? barcode : sku;
    final name = row.cells['name']?.displayValue.trim() ?? '';
    final unit = row.cells['unit']?.displayValue.trim() ?? 'pcs';

    return StockCountItemInput(
      sessionId: sessionId,
      sku: resolvedSku,
      barcode: resolvedBarcode,
      name: name.isNotEmpty ? name : resolvedSku,
      unit: unit.isEmpty ? 'pcs' : unit,
      subUnitFactor: parsePositiveInt(
        row.cells['sub_unit_factor']?.displayValue,
        fallback: 1,
      ),
      analyticalUnitFactor: parsePositiveInt(
        row.cells['analytical_unit_factor']?.displayValue,
        fallback: 1,
      ),
      expectedMainQty: parseSignedInt(
        row.cells['expected_main_qty']?.displayValue,
      ),
      expectedSubQty: parseSignedInt(
        row.cells['expected_sub_qty']?.displayValue,
      ),
      expectedAnalyticalQty: parseSignedInt(
        row.cells['expected_analytical_qty']?.displayValue,
      ),
    );
  }

  static int parsePositiveInt(String? raw, {required int fallback}) {
    final parsed = double.tryParse(raw?.trim() ?? '')?.round();
    if (parsed == null || parsed < 1) return fallback;
    return parsed;
  }

  static int parseSignedInt(String? raw) {
    final parsed = double.tryParse(raw?.trim() ?? '')?.round();
    if (parsed == null) return 0;
    const maxQty = 1 << 28;
    return parsed.clamp(-maxQty, maxQty);
  }

  static int parseNonNegativeInt(String? raw) {
    final parsed = double.tryParse(raw?.trim() ?? '')?.round();
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }
}
