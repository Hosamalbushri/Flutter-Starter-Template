import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../models/barcode_qr_models.dart';
import 'app_barcode_batch_scanner_screen.dart';
import 'app_barcode_scanner_view.dart';

/// Helper to open [AppBarcodeScannerScreen] or [AppBarcodeBatchScannerScreen]
/// from any feature on the root navigator.
abstract final class BarcodeScannerHelper {
  static Future<BarcodeScanResult?> openScanner(
    BuildContext context, {
    BarcodeScanConfig config = const BarcodeScanConfig(),
  }) {
    return Navigator.of(context, rootNavigator: true).push<BarcodeScanResult>(
      MaterialPageRoute<BarcodeScanResult>(
        builder: (_) => AppBarcodeScannerScreen(config: config),
      ),
    );
  }

  static Future<List<BarcodeBatchItem>?> openBatchScanner(
    BuildContext context, {
    BarcodeScanConfig config = const BarcodeScanConfig(
      autoCloseOnDetect: false,
    ),
  }) {
    return Navigator.of(
      context,
      rootNavigator: true,
    ).push<List<BarcodeBatchItem>>(
      MaterialPageRoute<List<BarcodeBatchItem>>(
        builder: (_) => AppBarcodeBatchScannerScreen(config: config),
      ),
    );
  }
}

/// Full-screen single-code barcode/QR scanner page with an edge-to-edge
/// camera viewport and translucent top bar.
class AppBarcodeScannerScreen extends StatefulWidget {
  const AppBarcodeScannerScreen({
    super.key,
    this.config = const BarcodeScanConfig(),
    this.onDetect,
  });

  final BarcodeScanConfig config;
  final ValueChanged<BarcodeScanResult>? onDetect;

  @override
  State<AppBarcodeScannerScreen> createState() =>
      _AppBarcodeScannerScreenState();
}

class _AppBarcodeScannerScreenState extends State<AppBarcodeScannerScreen> {
  bool _popped = false;

  void _handleDetect(BarcodeScanResult result) {
    widget.onDetect?.call(result);
    if (widget.config.autoCloseOnDetect && !_popped && mounted) {
      _popped = true;
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final title =
        widget.config.title ?? l10n?.barcodeQrScannerTitle ?? 'Scan Code';

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: Colors.white),
          ),
        ),
      ),
      body: AppBarcodeScannerView(
        config: widget.config,
        onDetect: _handleDetect,
      ),
    );
  }
}
