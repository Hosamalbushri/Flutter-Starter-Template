import 'dart:async';
import 'dart:collection';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../models/barcode_qr_models.dart';
import '../models/barcode_qr_settings.dart';
import 'app_barcode_scanner_screen.dart';
import 'app_barcode_scanner_view.dart';

/// Callback invoked immediately for each scanned code in rapid mode.
typedef RapidBarcodeScanHandler =
    FutureOr<BarcodeRapidScanFeedback?> Function(BarcodeScanResult result);

/// Full-screen instant/rapid-fire barcode scanner that keeps the camera open,
/// processes each scan immediately via [onCodeScanned], and displays live
/// non-blocking feedback without modal interruptions.
class AppBarcodeRapidScannerScreen extends StatefulWidget {
  const AppBarcodeRapidScannerScreen({
    super.key,
    required this.onCodeScanned,
    this.config,
    this.title,
    this.scannerViewBuilder,
  });

  final RapidBarcodeScanHandler onCodeScanned;
  final BarcodeScanConfig? config;
  final String? title;

  /// Optional builder used in tests to inject a mock scanner viewport.
  final Widget Function(
    BuildContext context,
    BarcodeScanConfig config,
    ValueChanged<BarcodeScanResult> onDetect,
  )?
  scannerViewBuilder;

  @override
  State<AppBarcodeRapidScannerScreen> createState() =>
      _AppBarcodeRapidScannerScreenState();
}

class _AppBarcodeRapidScannerScreenState
    extends State<AppBarcodeRapidScannerScreen> {
  final List<_RapidScanEntry> _recent = [];
  final ListQueue<BarcodeScanResult> _queue = ListQueue<BarcodeScanResult>();
  final Set<String> _queuedCodes = <String>{};
  bool _processing = false;
  int _scanCount = 0;
  BarcodeRapidScanFeedback? _latestFeedback;
  String? _latestCode;

  BarcodeScanConfig _resolveConfig() {
    if (widget.config != null) return widget.config!;
    final settings =
        BarcodeScannerHelper.settingsResolver?.call() ??
        const BarcodeQrSettings();
    return settings.toScanConfig(
      autoCloseOnDetect: false,
      title: widget.title,
    );
  }

  Future<void> _handleDetect(BarcodeScanResult result) async {
    if (_processing) {
      // Queue distinct rapid scans in O(1) while DB/BLoC is busy.
      if (_queue.length < 16 && _queuedCodes.add(result.rawValue)) {
        _queue.addLast(result);
      }
      return;
    }

    setState(() => _processing = true);
    var current = result;
    try {
      while (true) {
        final feedback = await widget.onCodeScanned(current);
        if (!mounted) return;
        setState(() {
          _scanCount++;
          _latestCode = current.rawValue;
          _latestFeedback =
              feedback ??
              BarcodeRapidScanFeedback(
                status: BarcodeRapidScanStatus.matched,
                title: current.rawValue,
              );
          _recent.insert(
            0,
            _RapidScanEntry(
              code: current.rawValue,
              feedback: _latestFeedback!,
              scannedAt: current.scannedAt,
            ),
          );
          if (_recent.length > 15) {
            _recent.removeLast();
          }
        });
        if (_queue.isEmpty) break;
        current = _queue.removeFirst();
        _queuedCodes.remove(current.rawValue);
      }
    } finally {
      if (mounted) {
        setState(() => _processing = false);
      } else {
        _processing = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final config = _resolveConfig();
    final title =
        widget.title ??
        config.title ??
        (isRtl
            ? 'المسح الفوري السريع'
            : l10n?.barcodeQrScannerTitle ?? 'Rapid Scan');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(_scanCount),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: Text(
                isRtl ? 'إنهاء ($_scanCount)' : 'Done ($_scanCount)',
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 6,
            child: Stack(
              children: [
                if (widget.scannerViewBuilder != null)
                  widget.scannerViewBuilder!(context, config, _handleDetect)
                else
                  AppBarcodeScannerView(
                    config: config,
                    onDetect: _handleDetect,
                  ),
                if (_processing)
                  Positioned(
                    bottom: AppSpacing.sm,
                    left: AppSpacing.md,
                    right: AppSpacing.md,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              isRtl ? 'جاري الفحص...' : 'Checking...',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (_latestFeedback != null)
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.md,
                    right: AppSpacing.md,
                    child: _RapidFeedbackBanner(
                      code: _latestCode ?? '',
                      feedback: _latestFeedback!,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
              ),
              child: _recent.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          isRtl
                              ? 'وجّه الكاميرا نحو الباركود للمسح الفوري المتواصل'
                              : 'Point camera at barcodes for continuous instant scan',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: _recent.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (ctx, i) {
                        final entry = _recent[i];
                        return _RapidRecentRow(entry: entry);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}


class _RapidScanEntry {
  const _RapidScanEntry({
    required this.code,
    required this.feedback,
    required this.scannedAt,
  });

  final String code;
  final BarcodeRapidScanFeedback feedback;
  final DateTime scannedAt;
}

class _RapidFeedbackBanner extends StatelessWidget {
  const _RapidFeedbackBanner({
    required this.code,
    required this.feedback,
  });

  final String code;
  final BarcodeRapidScanFeedback feedback;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final (bgColor, icon) = switch (feedback.status) {
      BarcodeRapidScanStatus.matched => (
        semantic.success,
        Icons.check_circle_rounded,
      ),
      BarcodeRapidScanStatus.notFound => (
        semantic.warning,
        Icons.help_outline_rounded,
      ),
      BarcodeRapidScanStatus.error => (
        Theme.of(context).colorScheme.error,
        Icons.error_outline_rounded,
      ),
      BarcodeRapidScanStatus.ignored => (
        Colors.black87,
        Icons.visibility_off_outlined,
      ),
    };

    return Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: Container(
          key: ValueKey('${feedback.status.name}:${feedback.title}:$code'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: bgColor.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(AppRadius.full),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  feedback.subtitle != null
                      ? '${feedback.title} • ${feedback.subtitle}'
                      : feedback.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (feedback.badgeText != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(
                    feedback.badgeText!,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


class _RapidRecentRow extends StatelessWidget {
  const _RapidRecentRow({required this.entry});

  final _RapidScanEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;
    final statusColor = switch (entry.feedback.status) {
      BarcodeRapidScanStatus.matched => semantic.success,
      BarcodeRapidScanStatus.notFound => semantic.warning,
      BarcodeRapidScanStatus.error => scheme.error,
      BarcodeRapidScanStatus.ignored => scheme.onSurfaceVariant,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.feedback.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  entry.feedback.subtitle ?? entry.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (entry.feedback.badgeText != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                entry.feedback.badgeText!,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

