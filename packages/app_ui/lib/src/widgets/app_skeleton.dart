import 'package:flutter/material.dart';

import '../../app_ui.dart';

/// Animates a bright highlight sweeping across its [child] subtree.
///
/// Wrap one or more [AppSkeleton] shapes in a single [AppShimmer] so they all
/// share one synchronized sweep. The highlight is painted over the opaque parts
/// of the subtree using [BlendMode.srcATop], so the shapes' own color only acts
/// as a fallback when [enabled] is `false`.
class AppShimmer extends StatefulWidget {
  const AppShimmer({
    super.key,
    required this.child,
    this.enabled = true,
    this.duration = AppDurations.shimmer,
  });

  final Widget child;

  /// When `false`, the static placeholder shapes are shown without animation.
  final bool enabled;

  /// Time for one full left-to-right sweep.
  final Duration duration;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
  }

  bool _shouldAnimate(BuildContext context) =>
      widget.enabled && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shouldAnimate(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(AppShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (_shouldAnimate(context) && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_shouldAnimate(context) && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shouldAnimate(context)) return widget.child;

    final base = context.semanticColors.skeletonBase;
    final highlight = context.semanticColors.skeletonHighlight;

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) => LinearGradient(
              colors: [base, highlight, base],
              stops: const [0.2, 0.5, 0.8],
              transform: _SlidingGradientTransform(
                _controller.value,
                isRtl: isRtl,
              ),
            ).createShader(bounds),
            child: child,
          );
        },
      ),
    );
  }
}

/// Translates a gradient horizontally to drive the shimmer sweep.
class _SlidingGradientTransform extends GradientTransform {
  const _SlidingGradientTransform(this.slidePercent, {required this.isRtl});

  final double slidePercent;
  final bool isRtl;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final directionFactor = isRtl
        ? (1 - slidePercent * 2)
        : (slidePercent * 2 - 1);
    return Matrix4.translationValues(
      bounds.width * directionFactor,
      0,
      0,
    );
  }
}

/// A single placeholder shape used to compose loading skeletons.
///
/// Place these inside an [AppShimmer] to animate them. Use [AppSkeleton.line]
/// for text rows, [AppSkeleton.circle] for avatars, and the default
/// constructor for blocks such as images or cards.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = AppSpacing.lg,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.sm)),
  }) : shape = BoxShape.rectangle;

  /// A thin rounded bar approximating a line of text.
  const AppSkeleton.line({
    super.key,
    this.width,
    this.height = AppSpacing.md,
  }) : shape = BoxShape.rectangle,
       borderRadius = const BorderRadius.all(Radius.circular(AppRadius.xs));

  /// A circular placeholder, e.g. an avatar.
  const AppSkeleton.circle({super.key, required double size})
    : width = size,
      height = size,
      shape = BoxShape.circle,
      borderRadius = null;

  final double? width;
  final double height;
  final BoxShape shape;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: context.semanticColors.skeletonBase,
          shape: shape,
          borderRadius: shape == BoxShape.circle ? null : borderRadius,
        ),
      ),
    );
  }
}

/// Wraps a custom skeleton [child] layout in a synchronized [AppShimmer]
/// with a fast fade-in transition.
///
/// Use this when a screen needs a loading skeleton that mirrors its exact
/// layout (headers, tabs, cards, grids, etc.).
class AppSkeletonView extends StatelessWidget {
  const AppSkeletonView({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      enabled: enabled,
      child: child,
    ).animateFadeIn(duration: AppDurations.fast);
  }
}

/// A horizontal row of pill-shaped skeleton placeholders mimicking a tab bar
/// or filter chip strip.
class AppSkeletonTabs extends StatelessWidget {
  const AppSkeletonTabs({
    super.key,
    this.tabCount = 4,
    this.tabWidths = const [72, 88, 96, 80],
    this.height = 34,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
  });

  final int tabCount;
  final List<double> tabWidths;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            for (var i = 0; i < tabCount; i++) ...[
              AppSkeleton(
                width: tabWidths[i % tabWidths.length],
                height: height,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.full),
                ),
              ),
              if (i < tabCount - 1) const SizedBox(width: AppSpacing.sm),
            ],
          ],
        ),
      ),
    );
  }
}

/// A card-shaped skeleton container matching [AppCard] styling so screens can
/// compose custom card skeletons without duplicating card decoration.
class AppSkeletonCard extends StatelessWidget {
  const AppSkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    this.borderRadius = AppRadius.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: child,
    );
  }
}

/// A skeleton placeholder shaped like a [ListTile]: a leading square, a wide
/// title line, and a shorter subtitle line.
class AppSkeletonListTile extends StatelessWidget {
  const AppSkeletonListTile({super.key, this.hasLeading = true});

  /// Whether to render the leading square placeholder.
  final bool hasLeading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          if (hasLeading) ...[
            const AppSkeleton(
              width: AppIconSize.xxl,
              height: AppIconSize.xxl,
            ),
            const SizedBox(width: AppSpacing.lg),
          ],
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton.line(width: 180),
                SizedBox(height: AppSpacing.sm),
                AppSkeleton.line(width: 120),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A shimmering list of skeleton items for full-screen or section loading.
///
/// Defaults to [AppSkeletonListTile]s separated by [Divider]s, and accepts
/// custom [itemBuilder], [separatorBuilder], [padding], and [header] widgets
/// so each screen can mirror its actual layout.
class AppSkeletonList extends StatelessWidget {
  const AppSkeletonList({
    super.key,
    this.itemCount = 8,
    this.hasLeading = true,
    this.itemBuilder,
    this.separatorBuilder,
    this.padding,
    this.header,
    this.shrinkWrap = false,
    this.physics = const NeverScrollableScrollPhysics(),
  });

  final int itemCount;
  final bool hasLeading;
  final IndexedWidgetBuilder? itemBuilder;
  final IndexedWidgetBuilder? separatorBuilder;
  final EdgeInsetsGeometry? padding;
  final Widget? header;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final list = ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: physics,
      padding: padding,
      itemCount: itemCount,
      separatorBuilder: separatorBuilder ?? (_, _) => const Divider(height: 1),
      itemBuilder:
          itemBuilder ?? (_, _) => AppSkeletonListTile(hasLeading: hasLeading),
    );

    return AppSkeletonView(
      child: header == null
          ? list
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header!,
                Expanded(child: list),
              ],
            ),
    );
  }
}
