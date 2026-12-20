import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_ui.dart';

/// Centered branded loading indicator with 4 morphing diamond/circle tiles
/// matching the app design system's color scheme, sizing, and motion tokens.
class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.size = AppIconSize.loading, this.label});

  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      liveRegion: true,
      excludeSemantics: label != null,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BrandedLoadingMark(size: size),
            if (label != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                label!,
                style: context.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ).animateFadeIn(duration: AppDurations.fast),
    );
  }
}

class _BrandedLoadingMark extends StatefulWidget {
  const _BrandedLoadingMark({required this.size});

  final double size;

  @override
  State<_BrandedLoadingMark> createState() => _BrandedLoadingMarkState();
}

class _BrandedLoadingMarkState extends State<_BrandedLoadingMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1034),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.stop();
      _controller.value = 0.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final primary = scheme.primary;
    final secondary = Color.lerp(scheme.onSurface, scheme.primary, 0.28)!;

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _DiamondMorphPainter(
              progress: _controller.value,
              primaryColor: primary,
              secondaryColor: secondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _DiamondMorphPainter extends CustomPainter {
  const _DiamondMorphPainter({
    required this.progress,
    required this.primaryColor,
    required this.secondaryColor,
  });

  final double progress;
  final Color primaryColor;
  final Color secondaryColor;

  static const Cubic _ease = Cubic(0.333, 0, 0.667, 1);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final unit = math.min(size.width, size.height);

    // Phase 0..0.5: square -> circle while swinging outward/inward
    // Phase 0.5..1.0: circle -> square returning seamlessly
    final t = progress <= 0.5
        ? _ease.transform(progress * 2)
        : _ease.transform((1.0 - progress) * 2);

    final tileSide = unit * (0.28 + 0.03 * t);
    final halfSide = tileSide / 2;
    final orbitRadius = unit * (0.24 + 0.09 * t);
    final cornerRadius = halfSide * t;
    final rotationShift = _ease.transform(progress) * (math.pi / 2);

    final primaryPaint = Paint()..color = primaryColor;
    final secondaryPaint = Paint()..color = secondaryColor;

    for (var i = 0; i < 4; i++) {
      final angle = (i * math.pi / 2) + rotationShift;
      final dx = center.dx + math.cos(angle) * orbitRadius;
      final dy = center.dy + math.sin(angle) * orbitRadius;

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(angle + math.pi / 4);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: tileSide,
        height: tileSide,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cornerRadius)),
        i.isOdd ? primaryPaint : secondaryPaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_DiamondMorphPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor;
}
