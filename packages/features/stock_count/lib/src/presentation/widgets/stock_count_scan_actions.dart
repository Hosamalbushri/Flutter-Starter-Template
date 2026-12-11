import 'package:barcode_qr/barcode_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';

/// Shared barcode scanning triggers that dispatch results to [StockCountDetailBloc].
abstract final class StockCountScanActions {
  static Future<void> openSingleScan(BuildContext context) async {
    final result = await BarcodeScannerHelper.openScanner(context);
    if (result != null && context.mounted) {
      await HapticFeedback.mediumImpact();
      if (!context.mounted) return;
      context.read<StockCountDetailBloc>().add(
        StockCountBarcodeScanned(result.rawValue),
      );
    }
  }

  static Future<void> openBatchScan(BuildContext context) async {
    final results = await BarcodeScannerHelper.openBatchScanner(context);
    if (results != null && results.isNotEmpty && context.mounted) {
      await HapticFeedback.mediumImpact();
      if (!context.mounted) return;
      context.read<StockCountDetailBloc>().add(StockCountBatchScanned(results));
    }
  }
}
