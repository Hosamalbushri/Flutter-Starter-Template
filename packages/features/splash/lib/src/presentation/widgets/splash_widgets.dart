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
              const Spacer(flex: 3),
              Center(
                child: SizedBox(
                  width: 156,
                  height: 156,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 156,
                        height: 156,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.primary.withValues(
                            alpha: isDark ? 0.07 : 0.04,
                          ),
                        ),
                      ),
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.primary.withValues(
                            alpha: isDark ? 0.14 : 0.08,
                          ),
                          border: Border.all(
                            color: colorScheme.primary.withValues(
                              alpha: isDark ? 0.22 : 0.14,
                            ),
                            width: AppBorderWidth.hairline,
                          ),
                        ),
                      ),
                      Container(
                        width: 88,
                        height: 88,
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? colorScheme.surfaceContainerHigh
                              : colorScheme.surfaceContainerLowest,
                          border: Border.all(
                            color: colorScheme.primary.withValues(alpha: 0.28),
                            width: AppBorderWidth.emphasized,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colorScheme.primary.withValues(
                                alpha: isDark ? 0.22 : 0.16,
                              ),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/icons/logo.png',
                            package: 'feature_splash',
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ).animateScale(),
              const SizedBox(height: AppSpacing.xl),
              Text(
                context.l10n.appTitle,
                textAlign: TextAlign.center,
                style: context.textTheme.headlineSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ).animateSlideUp(delay: AppDurations.medium),
              const Spacer(flex: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? colorScheme.surfaceContainerLow
                      : colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(
                      alpha: isDark ? 0.32 : 0.5,
                    ),
                    width: AppBorderWidth.hairline,
                  ),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(
                        color: colorScheme.shadow.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                  ],
                ),
                child: const _LoadingDots(),
              ).animateFadeIn(delay: AppDurations.slow),
              const SizedBox(height: AppSpacing.md),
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
          width: 8,
          height: 8,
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
