import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../app_ui.dart';

/// Descriptor for a single selectable filter chip inside [AppFilterBar].
@immutable
class AppFilterItem<T> {
  const AppFilterItem({
    required this.value,
    required this.label,
    this.count,
    this.icon,
    this.accentColor,
    this.semanticLabel,
  });

  final T value;
  final String label;
  final int? count;
  final FaIconData? icon;
  final Color? accentColor;
  final String? semanticLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppFilterItem<T> &&
          other.value == value &&
          other.label == label &&
          other.count == count &&
          other.icon == icon &&
          other.accentColor == accentColor &&
          other.semanticLabel == semanticLabel;

  @override
  int get hashCode =>
      Object.hash(value, label, count, icon, accentColor, semanticLabel);
}

/// Horizontal or wrapped bar of accessible, theme-tokenized filter pills.
class AppFilterBar<T> extends StatelessWidget {
  const AppFilterBar({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    this.wrap = false,
  });

  final List<AppFilterItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    if (wrap) {
      return Padding(
        padding: padding,
        child: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final item in items)
              _AppFilterChip<T>(
                key: ValueKey<T>(item.value),
                item: item,
                isSelected: item.value == selectedValue,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(item.value);
                },
              ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            _AppFilterChip<T>(
              key: ValueKey<T>(items[i].value),
              item: items[i],
              isSelected: items[i].value == selectedValue,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(items[i].value);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _AppFilterChip<T> extends StatelessWidget {
  const _AppFilterChip({
    super.key,
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final AppFilterItem<T> item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final semantic = context.semanticColors;
    final isDark = context.isDark;
    final accent = item.accentColor;

    final Color backgroundColor;
    final Color foregroundColor;
    final Color borderColor;
    final Color countBackgroundColor;

    if (isSelected) {
      if (accent != null) {
        backgroundColor = accent.withValues(alpha: isDark ? 0.24 : 0.14);
        foregroundColor = accent;
        borderColor = accent;
        countBackgroundColor = accent.withValues(alpha: isDark ? 0.24 : 0.16);
      } else {
        backgroundColor = colorScheme.primaryContainer;
        foregroundColor = colorScheme.onPrimaryContainer;
        borderColor = colorScheme.primary;
        countBackgroundColor = colorScheme.primary.withValues(
          alpha: isDark ? 0.26 : 0.14,
        );
      }
    } else {
      backgroundColor = colorScheme.surfaceContainerLow;
      foregroundColor = colorScheme.onSurfaceVariant;
      borderColor = semantic.divider;
      countBackgroundColor = colorScheme.surfaceContainerHighest;
    }

    final semanticText =
        item.semanticLabel ??
        (item.count != null ? '${item.label} (${item.count})' : item.label);

    return Semantics(
      button: true,
      selected: isSelected,
      label: semanticText,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: AppDurations.fast,
                curve: Curves.easeOutCubic,
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(
                    color: borderColor,
                    width: isSelected
                        ? AppBorderWidth.emphasized
                        : AppBorderWidth.hairline,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.icon != null) ...[
                      FaIcon(
                        item.icon,
                        size: AppIconSize.xs,
                        color: foregroundColor,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(context.textTheme)?.copyWith(
                          color: foregroundColor,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (item.count != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs + AppSpacing.xxs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: countBackgroundColor,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          '${item.count}',
                          maxLines: 1,
                          style: context.textTheme.labelSmall?.copyWith(
                            color: foregroundColor,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
