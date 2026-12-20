import 'dart:async';
import 'dart:ui';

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
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final ms.MobileScannerController _controller;
  late final bool _ownsController;
  late final AnimationController _scanLineController;
  String? _lastValue;
  DateTime? _lastDetectedAt;
  bool _torchOn = false;
  bool _justDetected = false;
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
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        ms.MobileScannerController(
          autoStart: kIsWeb,
          cameraResolution: const Size(1280, 720),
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
      if (widget.config.autoStartTorch && !_torchOn && mounted) {
        await _controller.toggleTorch();
        if (mounted) {
          setState(() => _torchOn = true);
        }
      }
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
    _scanLineController.dispose();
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
      if (widget.config.enableSoundBeep) {
        unawaited(SystemSound.play(SystemSoundType.click));
      }
      if (mounted) {
        setState(() => _justDetected = true);
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 350), () {
            if (mounted) setState(() => _justDetected = false);
          }),
        );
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
      return const AppLoading();
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.no_photography_outlined,
                    size: AppIconSize.xl,
                    color: scheme.onErrorContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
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
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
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
        ),
      );
    }

    final hint = widget.config.hintText ?? l10n?.barcodeQrScanHint;
    final hasAnyAction =
        widget.config.allowTorch ||
        widget.config.allowCameraSwitch ||
        widget.config.allowGalleryPick;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final maxH = constraints.maxHeight;
        final maxFrameW = (maxW * 0.8).clamp(0.0, double.infinity);
        final minFrameW = maxFrameW < 160.0 ? maxFrameW : 160.0;
        final frameWidth = (_is1DOnly ? 290.0 : 250.0).clamp(
          minFrameW,
          maxFrameW,
        );
        final maxFrameH = (maxH * 0.55).clamp(0.0, double.infinity);
        final minFrameH = maxFrameH < 110.0 ? maxFrameH : 110.0;
        final frameHeight = (_is1DOnly ? 140.0 : 250.0).clamp(
          minFrameH,
          maxFrameH,
        );
        // Slightly raise the cutout center so the bottom HUD never overlaps it.
        final minCenterY = (frameHeight / 2 + 16).clamp(0.0, maxH);
        final maxCenterY = (maxH - frameHeight / 2 - 16).clamp(
          minCenterY,
          maxH,
        );
        final centerY = (maxH * 0.44).clamp(minCenterY, maxCenterY);
        final windowRect = Rect.fromCenter(
          center: Offset(maxW / 2, centerY),
          width: frameWidth,
          height: frameHeight,
        );

        final activeColor = _justDetected
            ? context.semanticColors.success
            : scheme.primary;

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
                scanWindow: widget.config.useScanWindow ? windowRect : null,
                onDetect: _handleCapture,
              ),
              AnimatedBuilder(
                animation: _scanLineController,
                builder: (context, _) => CustomPaint(
                  painter: _ScannerOverlayPainter(
                    windowRect: windowRect,
                    cornerColor: activeColor,
                    scanProgress: _scanLineController.value,
                    isDetected: _justDetected,
                  ),
                ),
              ),
              if (hint != null && hint.isNotEmpty)
                Positioned(
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  top: () {
                    final minTop = MediaQuery.paddingOf(context).top + 56;
                    final maxTop = (maxH - 180).clamp(minTop, maxH);
                    return (windowRect.top - 48).clamp(minTop, maxTop);
                  }(),
                  child: Center(
                    child: _FrostedPill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        child: Text(
                          hint,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.lg,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.config.enableZoom) ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: _FrostedPill(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xxs,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.zoom_out,
                                  size: 18,
                                  color: Colors.white70,
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 2.5,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 7,
                                      ),
                                      overlayShape:
                                          const RoundSliderOverlayShape(
                                            overlayRadius: 14,
                                          ),
                                      activeTrackColor: Colors.white,
                                      inactiveTrackColor: Colors.white24,
                                      thumbColor: Colors.white,
                                    ),
                                    child: Slider(
                                      value: _zoomScale,
                                      onChanged: (value) =>
                                          unawaited(_setZoom(value)),
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(1 + _zoomScale).toStringAsFixed(1)}x',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: Colors.white,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (hasAnyAction)
                      _FrostedPill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.config.allowTorch)
                                _DockActionButton(
                                  icon: _torchOn
                                      ? Icons.flash_on_rounded
                                      : Icons.flash_off_rounded,
                                  active: _torchOn,
                                  activeColor: scheme.primary,
                                  onPressed: _toggleTorch,
                                ),
                              if (widget.config.allowCameraSwitch)
                                _DockActionButton(
                                  icon: Icons.cameraswitch_rounded,
                                  onPressed: _switchCamera,
                                ),
                              if (widget.config.allowGalleryPick)
                                _DockActionButton(
                                  icon: Icons.photo_library_rounded,
                                  onPressed: _pickFromGallery,
                                ),
                            ],
                          ),
                        ),
                      ),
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

class _FrostedPill extends StatelessWidget {
  const _FrostedPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DockActionButton extends StatelessWidget {
  const _DockActionButton({
    required this.icon,
    required this.onPressed,
    this.active = false,
    this.activeColor,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final bool active;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: IconButton(
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: active
              ? (activeColor ?? Theme.of(context).colorScheme.primary)
              : Colors.white.withValues(alpha: 0.12),
          foregroundColor: Colors.white,
          fixedSize: const Size(46, 46),
        ),
        icon: Icon(icon, size: 22),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  const _ScannerOverlayPainter({
    required this.windowRect,
    required this.cornerColor,
    required this.scanProgress,
    required this.isDetected,
  });

  final Rect windowRect;
  final Color cornerColor;
  final double scanProgress;
  final bool isDetected;

  @override
  void paint(Canvas canvas, Size size) {
    const cornerRadius = AppRadius.lg;
    final cutout = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(
          windowRect,
          const Radius.circular(cornerRadius),
        ),
      );

    canvas.drawPath(
      cutout,
      Paint()..color = Colors.black.withValues(alpha: 0.56),
    );

    // Subtle inner border around cutout.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        windowRect,
        const Radius.circular(cornerRadius),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: isDetected ? 0.65 : 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Animated horizontal laser beam clipped to the scan window.
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        windowRect.deflate(6),
        const Radius.circular(cornerRadius - 4),
      ),
    );
    final beamY = windowRect.top + 10 + (windowRect.height - 20) * scanProgress;
    final beamRect = Rect.fromLTWH(
      windowRect.left + 8,
      beamY - 1.5,
      windowRect.width - 16,
      3,
    );
    final beamPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          cornerColor.withValues(alpha: 0),
          cornerColor.withValues(alpha: 0.9),
          cornerColor.withValues(alpha: 0),
        ],
      ).createShader(beamRect);
    canvas.drawRect(beamRect, beamPaint);
    canvas.restore();

    // Pro L-shaped corner brackets.
    const len = 26.0;
    const r = cornerRadius;
    final bracketPaint = Paint()
      ..color = cornerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = isDetected ? 4.5 : 3.5
      ..strokeCap = StrokeCap.round;

    final l = windowRect.left;
    final t = windowRect.top;
    final right = windowRect.right;
    final b = windowRect.bottom;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(l, t + len)
        ..lineTo(l, t + r)
        ..arcToPoint(Offset(l + r, t), radius: const Radius.circular(r))
        ..lineTo(l + len, t),
      bracketPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(right - len, t)
        ..lineTo(right - r, t)
        ..arcToPoint(Offset(right, t + r), radius: const Radius.circular(r))
        ..lineTo(right, t + len),
      bracketPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(right, b - len)
        ..lineTo(right, b - r)
        ..arcToPoint(Offset(right - r, b), radius: const Radius.circular(r))
        ..lineTo(right - len, b),
      bracketPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(l + len, b)
        ..lineTo(l + r, b)
        ..arcToPoint(Offset(l, b - r), radius: const Radius.circular(r))
        ..lineTo(l, b - len),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.windowRect != windowRect ||
      oldDelegate.cornerColor != cornerColor ||
      oldDelegate.scanProgress != scanProgress ||
      oldDelegate.isDetected != isDetected;
}
