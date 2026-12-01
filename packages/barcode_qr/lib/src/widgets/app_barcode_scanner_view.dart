import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:localization/localization.dart';
import 'package:mobile_scanner/mobile_scanner.dart' as ms;
import 'package:permission_handler/permission_handler.dart';

import '../models/barcode_qr_models.dart';

/// Embeddable camera & gallery barcode/QR scanner with lifecycle management,
/// duplicate-detection cooldown, pinch-to-zoom, permission handling, torch
/// toggle, and camera switching.
class AppBarcodeScannerView extends StatefulWidget {
  const AppBarcodeScannerView({
    super.key,
    required this.onDetect,
    this.onDetectAll,
    this.onNoCodeFound,
    this.config = const BarcodeScanConfig(),
    this.controller,
    this.onError,
  });

  final ValueChanged<BarcodeScanResult> onDetect;
  final ValueChanged<List<BarcodeScanResult>>? onDetectAll;
  final VoidCallback? onNoCodeFound;
  final BarcodeScanConfig config;
  final ms.MobileScannerController? controller;
  final ValueChanged<Object>? onError;

  @override
  State<AppBarcodeScannerView> createState() => _AppBarcodeScannerViewState();
}

class _AppBarcodeScannerViewState extends State<AppBarcodeScannerView>
    with WidgetsBindingObserver {
  late final ms.MobileScannerController _controller;
  late final bool _ownsController;
  String? _lastValue;
  DateTime? _lastDetectedAt;
  bool _torchOn = false;
  double _zoomScale = 0;
  double _baseZoomScale = 0;
  bool _checkingPermission = false;
  bool _permissionDenied = false;

  bool get _is1DOnly =>
      widget.config.allowedFormats.isNotEmpty &&
      widget.config.allowedFormats.every((f) => !f.is2D);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        ms.MobileScannerController(
          autoStart: kIsWeb,
          formats: widget.config.allowedFormats
              .map((f) => f.toMobileScannerFormat())
              .toList(growable: false),
        );
    if (_ownsController && !kIsWeb) {
      _checkingPermission = true;
      unawaited(_checkCameraPermission(requestIfNeeded: true));
    }
  }

  Future<void> _checkCameraPermission({required bool requestIfNeeded}) async {
    try {
      var status = await Permission.camera.status;
      if (requestIfNeeded && status.isDenied) {
        status = await Permission.camera.request();
      }
      final denied = status.isDenied || status.isPermanentlyDenied;
      if (!mounted) return;
      setState(() {
        _checkingPermission = false;
        _permissionDenied = denied;
      });
      if (!denied) {
        unawaited(_startController());
      }
    } on Object catch (_) {
      if (!mounted) return;
      setState(() {
        _checkingPermission = false;
        _permissionDenied = false;
      });
      unawaited(_startController());
    }
  }

  Future<void> _startController() async {
    if (!mounted || _permissionDenied || _checkingPermission) return;
    if (_controller.value.isRunning || _controller.value.isStarting) return;
    try {
      await _controller.start();
    } on ms.MobileScannerException catch (error) {
      if (error.errorCode == ms.MobileScannerErrorCode.controllerInitializing) {
        return;
      }
      widget.onError?.call(error);
    } on Object catch (error) {
      widget.onError?.call(error);
    }
  }

  Future<void> _stopController() async {
    if (!_controller.value.isRunning && !_controller.value.isStarting) return;
    try {
      await _controller.stop();
    } on Object catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_ownsController || _checkingPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (_permissionDenied && !kIsWeb) {
          unawaited(_checkCameraPermission(requestIfNeeded: false));
        } else {
          unawaited(_startController());
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(_stopController());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _handleCapture(ms.BarcodeCapture capture) {
    final now = DateTime.now();
    final results = <BarcodeScanResult>[];
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      results.add(
        BarcodeScanResult(
          rawValue: raw,
          format: BarcodeCodeFormat.fromMobileScanner(barcode.format),
          displayValue: barcode.displayValue,
          scannedAt: now,
        ),
      );
    }
    if (results.isEmpty) return;

    widget.onDetectAll?.call(results);

    for (final result in results) {
      if (_lastValue == result.rawValue &&
          _lastDetectedAt != null &&
          now.difference(_lastDetectedAt!) < widget.config.cooldown) {
        continue;
      }
      _lastValue = result.rawValue;
      _lastDetectedAt = now;
      if (widget.config.enableHaptics) {
        unawaited(HapticFeedback.mediumImpact());
      }
      widget.onDetect(result);
      break;
    }
  }

  Future<void> _setZoom(double next) async {
    final clamped = next.clamp(0.0, 1.0);
    setState(() => _zoomScale = clamped);
    try {
      await _controller.setZoomScale(clamped);
    } on Object catch (error) {
      widget.onError?.call(error);
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
      if (mounted) {
        setState(() => _torchOn = !_torchOn);
      }
    } on Object catch (error) {
      widget.onError?.call(error);
    }
  }

  Future<void> _switchCamera() async {
    try {
      await _controller.switchCamera();
    } on Object catch (error) {
      widget.onError?.call(error);
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final capture = await _controller.analyzeImage(file.path);
      if (capture == null || capture.barcodes.isEmpty) {
        widget.onNoCodeFound?.call();
        return;
      }
      _handleCapture(capture);
    } on Object catch (error) {
      widget.onError?.call(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);

    if (_checkingPermission) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.no_photography_outlined,
                size: AppIconSize.xl,
                color: scheme.error,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n?.barcodeQrCameraPermissionTitle ??
                    'Camera Permission Required',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n?.barcodeQrCameraPermissionMessage ??
                    'Grant camera access to scan barcodes and QR codes.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: openAppSettings,
                icon: const Icon(Icons.settings_outlined),
                label: Text(
                  l10n?.barcodeQrOpenSettingsAction ?? 'Open Settings',
                ),
              ),
              if (widget.config.allowGalleryPick) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _pickFromGallery,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(
                    l10n?.barcodeQrPickGalleryAction ?? 'Scan from Gallery',
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final hint = widget.config.hintText ?? l10n?.barcodeQrScanHint;

    return LayoutBuilder(
      builder: (context, constraints) {
        final frameWidth = _is1DOnly ? 280.0 : 240.0;
        final frameHeight = _is1DOnly ? 140.0 : 240.0;
        final scanWindow = widget.config.useScanWindow
            ? Rect.fromCenter(
                center: Offset(
                  constraints.maxWidth / 2,
                  constraints.maxHeight / 2,
                ),
                width: frameWidth,
                height: frameHeight,
              )
            : null;

        return GestureDetector(
          onScaleStart: widget.config.enableZoom
              ? (_) => _baseZoomScale = _zoomScale
              : null,
          onScaleUpdate: widget.config.enableZoom
              ? (details) => unawaited(
                  _setZoom(_baseZoomScale + (details.scale - 1.0) * 0.5),
                )
              : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ms.MobileScanner(
                controller: _controller,
                scanWindow: scanWindow,
                onDetect: _handleCapture,
              ),
              Center(
                child: Container(
                  width: frameWidth,
                  height: frameHeight,
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.primary, width: 2.5),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                ),
              ),
              if (hint != null && hint.isNotEmpty)
                Positioned(
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  bottom: widget.config.enableZoom ? 136 : 96,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Text(
                        hint,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
              if (widget.config.enableZoom)
                Positioned(
                  left: AppSpacing.xl,
                  right: AppSpacing.xl,
                  bottom: 84,
                  child: Slider(
                    value: _zoomScale,
                    onChanged: (value) => unawaited(_setZoom(value)),
                  ),
                ),
              Positioned(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                bottom: AppSpacing.lg,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.config.allowTorch)
                      IconButton.filledTonal(
                        onPressed: _toggleTorch,
                        icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
                      ),
                    if (widget.config.allowCameraSwitch) ...[
                      const SizedBox(width: AppSpacing.md),
                      IconButton.filledTonal(
                        onPressed: _switchCamera,
                        icon: const Icon(Icons.cameraswitch_outlined),
                      ),
                    ],
                    if (widget.config.allowGalleryPick) ...[
                      const SizedBox(width: AppSpacing.md),
                      IconButton.filledTonal(
                        onPressed: _pickFromGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
