import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

class SplashContent extends StatelessWidget {
  const SplashContent({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.xxl,
          ),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 112,
                height: 112,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary.withValues(
                    alpha: isDark ? 0.16 : 0.08,
                  ),
                ),
                child: Container(
                  width: 84,
                  height: 84,
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? colorScheme.surfaceContainerHigh
                        : colorScheme.surfaceContainerLowest,
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.22),
                      width: AppBorderWidth.emphasized,
                    ),
                    boxShadow: [
                      if (!isDark)
                        BoxShadow(
                          color: colorScheme.primary.withValues(alpha: 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/icons/logo.png',
                      package: 'feature_splash',
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ).animateScale(),
              const SizedBox(height: AppSpacing.xl),
              Text(
                context.l10n.appTitle,
                textAlign: TextAlign.center,
                style: context.textTheme.headlineSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ).animateSlideUp(delay: AppDurations.medium),
              const Spacer(),
              const _LoadingDots().animateFadeIn(delay: AppDurations.slow),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three dots that pulse in sequence, a softer loading cue than a spinner.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots();

  static const int _count = 3;

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _count; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          _Dot(
            color: color,
            delay: Duration(milliseconds: i * 160),
          ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.delay});

  final Color color;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    return Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        )
        .animate(onPlay: (controller) => controller.repeat(reverse: true))
        .scaleXY(
          begin: 0.6,
          end: 1,
          duration: AppDurations.xslow,
          delay: delay,
          curve: Curves.easeInOut,
        )
        .fadeIn(begin: 0.4, duration: AppDurations.xslow);
  }
}
