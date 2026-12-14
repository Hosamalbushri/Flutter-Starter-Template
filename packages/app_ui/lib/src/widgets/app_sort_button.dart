import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../app_ui.dart';

/// Descriptor for a single sort option inside [AppSortButton].
@immutable
class AppSortOption<T> {
  const AppSortOption({
    required this.value,
    required this.label,
    required this.icon,
    this.shortLabel,
  });

  final T value;
  final String label;
  final FaIconData icon;
  final String? shortLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSortOption<T> &&
          other.value == value &&
          other.label == label &&
          other.icon == icon &&
          other.shortLabel == shortLabel;

  @override
  int get hashCode => Object.hash(value, label, icon, shortLabel);
}

/// Accessible sort selector backed by [PopupMenuButton] with icon-only and
/// compact labeled modes.
class AppSortButton<T> extends StatelessWidget {
  const AppSortButton({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.defaultValue,
    this.tooltip,
    this.showLabel = false,
  });

  final List<AppSortOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final T? defaultValue;
  final String? tooltip;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return const SizedBox.shrink();
    }

    final colorScheme = context.colorScheme;
    final semantic = context.semanticColors;
    final selectedOption = options.firstWhere(
      (option) => option.value == selectedValue,
      orElse: () => options.first,
    );
    final isActive = defaultValue != null && selectedValue != defaultValue;

    final backgroundColor = isActive
        ? colorScheme.primaryContainer
        : colorScheme.surfaceContainerLow;
    final foregroundColor = isActive
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    final borderColor = isActive ? colorScheme.primary : semantic.divider;
    final effectiveTooltip =
        tooltip ?? MaterialLocalizations.of(context).showMenuTooltip;
    final semanticLabel = tooltip != null
        ? '$tooltip: ${selectedOption.label}'
        : selectedOption.label;

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        child: PopupMenuButton<T>(
          initialValue: selectedValue,
          tooltip: effectiveTooltip,
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.circular(AppRadius.full),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          onSelected: (value) {
            HapticFeedback.selectionClick();
            onChanged(value);
          },
          itemBuilder: (menuContext) => [
            for (final option in options)
              PopupMenuItem<T>(
                value: option.value,
                child: _SortMenuItemRow<T>(
                  option: option,
                  isSelected: option.value == selectedValue,
                ),
              ),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: kMinInteractiveDimension,
              minHeight: kMinInteractiveDimension,
            ),
            child: Center(
              widthFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: showLabel ? AppSpacing.xs : 0,
                ),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(
                    color: borderColor,
                    width: isActive
                        ? AppBorderWidth.emphasized
                        : AppBorderWidth.hairline,
                  ),
                ),
                child: showLabel
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FaIcon(
                            selectedOption.icon,
                            size: AppIconSize.sm,
                            color: foregroundColor,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 168),
                            child: Text(
                              selectedOption.shortLabel ?? selectedOption.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label(context.textTheme)
                                  ?.copyWith(
                                    color: foregroundColor,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FaIcon(
                            FontAwesomeIcons.chevronDown,
                            size: AppIconSize.xs,
                            color: foregroundColor,
                          ),
                        ],
                      )
                    : Center(
                        widthFactor: 1,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            FaIcon(
                              selectedOption.icon,
                              size: AppIconSize.sm,
                              color: foregroundColor,
                            ),
                            if (isActive)
                              PositionedDirectional(
                                top: -2,
                                end: -3,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colorScheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const SizedBox.square(dimension: 6),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SortMenuItemRow<T> extends StatelessWidget {
  const _SortMenuItemRow({
    required this.option,
    required this.isSelected,
  });

  final AppSortOption<T> option;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fg = isSelected ? colorScheme.primary : colorScheme.onSurface;

    return Row(
      children: [
        FaIcon(
          option.icon,
          size: AppIconSize.sm,
          color: isSelected
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            option.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.secondaryBody(context.textTheme)?.copyWith(
              color: fg,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (isSelected) ...[
          const SizedBox(width: AppSpacing.sm),
          FaIcon(
            FontAwesomeIcons.check,
            size: AppIconSize.sm,
            color: colorScheme.primary,
          ),
        ],
      ],
    );
  }
}
