import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_settings.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';

/// Shared barcode scanning triggers that dispatch results to [StockCountDetailBloc].
abstract final class StockCountScanActions {
  /// Extracts the primary lookup code (GTIN for GS1-128, raw otherwise)
  /// and optional embedded GS1 quantity.
  static ({String lookupCode, int? gs1Qty}) resolveScannedCode(String rawCode) {
    final parsed = BarcodePayloadParser.parse(rawCode);
    final lookupCode = parsed is Gs1Payload && parsed.gtin.isNotEmpty
        ? parsed.gtin
        : rawCode.trim();
    final gs1Qty = parsed is Gs1Payload ? parsed.quantity : null;
    return (lookupCode: lookupCode, gs1Qty: gs1Qty);
  }

  /// Parses GS1-128 / plain codes and dispatches [StockCountBarcodeScanned]
  /// to [StockCountDetailBloc] (shared by single camera scan and HID scanners).
  static void dispatchScannedCode(BuildContext context, String rawCode) {
    final resolved = resolveScannedCode(rawCode);
    final gs1Qty = resolved.gs1Qty;
    final delta = gs1Qty != null && gs1Qty > 0 ? gs1Qty.toDouble() : 1.0;

    context.read<StockCountDetailBloc>().add(
      StockCountBarcodeScanned(resolved.lookupCode, delta: delta),
    );
  }

  static Future<void> openSingleScan(BuildContext context) async {
    final result = await BarcodeScannerHelper.openScanner(context);
    if (result != null && context.mounted) {
      await HapticFeedback.mediumImpact();
      if (!context.mounted) return;
      dispatchScannedCode(context, result.rawValue);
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

  /// Opens the continuous rapid-fire scanner that processes each scan
  /// immediately on [StockCountDetailBloc] and respects [StockCountSettings].
  static Future<void> openRapidScan(BuildContext context) async {
    final bloc = context.read<StockCountDetailBloc>();
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final l10n = context.l10n;

    await BarcodeScannerHelper.openRapidScanner(
      context,
      title: isRtl ? 'المسح الفوري السريع' : 'Rapid Scan',
      onCodeScanned: (result) async {
        final settings = StockCountSettings.current;
        final completer = Completer<StockCountItem?>();
        final resolved = resolveScannedCode(result.rawValue);
        final gs1Qty = resolved.gs1Qty;
        final delta = settings.rapidScanAutoIncrement
            ? (gs1Qty != null && gs1Qty > 0 ? gs1Qty.toDouble() : 1.0)
            : 0.0;

        bloc.add(
          StockCountBarcodeScanned(
            resolved.lookupCode,
            delta: delta,
            unit: settings.rapidScanDefaultUnit,
            suppressUnknownEffect:
                settings.unknownBarcodeBehavior !=
                    StockUnknownBarcodeBehavior.ask &&
                settings.unknownBarcodeBehavior !=
                    StockUnknownBarcodeBehavior.openAdd,
            onComplete: completer,
          ),
        );

        final item = await completer.future.timeout(
          const Duration(seconds: 5),
          onTimeout: () => null,
        );
        if (item != null) {
          final b = item.countedBreakdown;
          final qtyText =
              '${b.main}${item.hasSubUnit ? ' · ${b.sub}' : ''}'
              '${item.hasAnalyticalUnit ? ' · ${b.analytical}' : ''}';
          return BarcodeRapidScanFeedback(
            status: BarcodeRapidScanStatus.matched,
            title: item.name,
            subtitle: result.rawValue,
            badgeText: qtyText,
          );
        }

        return switch (settings.unknownBarcodeBehavior) {
          StockUnknownBarcodeBehavior.ignoreSilent => BarcodeRapidScanFeedback(
            status: BarcodeRapidScanStatus.ignored,
            title: result.rawValue,
            subtitle: isRtl ? 'غير موجود (تم التجاهل)' : 'Not found (ignored)',
          ),
          _ => BarcodeRapidScanFeedback(
            status: BarcodeRapidScanStatus.notFound,
            title: l10n.stockCountBarcodeUnknown(result.rawValue),
            subtitle: result.rawValue,
          ),
        };
      },
    );
  }

  /// Handles `StockUnknownBarcodeEffect` consistently according to
  /// `StockCountSettings.current.unknownBarcodeBehavior`.
  static Future<void> handleUnknownBarcode(
    BuildContext context, {
    required String barcode,
    required Future<void> Function(String barcode) onAsk,
    required Future<void> Function(String barcode) onOpenAdd,
  }) async {
    final behavior = StockCountSettings.current.unknownBarcodeBehavior;
    final bloc = context.read<StockCountDetailBloc>();
    final l10n = context.l10n;

    switch (behavior) {
      case StockUnknownBarcodeBehavior.ask:
        await onAsk(barcode);
      case StockUnknownBarcodeBehavior.openAdd:
        await onOpenAdd(barcode);
      case StockUnknownBarcodeBehavior.ignoreToast:
        AppSnackbar.show(
          context,
          message: l10n.stockCountBarcodeUnknown(barcode),
          variant: AppSnackbarVariant.warning,
        );
        bloc.add(const StockCountUnknownBarcodeDismissed());
      case StockUnknownBarcodeBehavior.ignoreSilent:
        bloc.add(const StockCountUnknownBarcodeDismissed());
    }
  }
}
