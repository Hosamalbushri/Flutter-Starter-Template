import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';
import 'package:theme/theme.dart';

import '../bloc/font_catalog_cubit.dart';
import '../widgets/font_picker_sheet.dart';

class SystemSettingsScreen extends StatefulWidget {
  const SystemSettingsScreen({super.key});

  @override
  State<SystemSettingsScreen> createState() => _SystemSettingsScreenState();
}

class _SystemSettingsScreenState extends State<SystemSettingsScreen> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: context.l10n.systemSettingsTitle,
      subtitle: context.l10n.systemSettingsSubtitle,
      padding: EdgeInsets.zero,
      body: AppPageLayout.settings(
        controller: _scrollController,
        child: BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LiveThemePreviewCard(state: state),
              const SizedBox(height: AppSpacing.xl),
              _SettingsSection(
                icon: FontAwesomeIcons.sliders,
                badgeColor: Colors.purple.shade500,
                title: context.l10n.systemSettingsAppearance,
                subtitle: context.l10n.systemSettingsAppearanceHint,
                children: [
                  _SettingLabel(context.l10n.profileAppearanceThemeLabel),
                  _ThemeModeControl(value: state.mode),
                  const SizedBox(height: AppSpacing.lg),
                  _SettingLabel(context.l10n.profileAppearanceColorLabel),
                  _ColorControl(value: state.scheme),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              _SettingsSection(
                icon: FontAwesomeIcons.font,
                badgeColor: Colors.indigo.shade500,
                title: context.l10n.systemSettingsTypography,
                subtitle: context.l10n.systemSettingsTypographyHint,
                children: [
                  _SettingLabel(context.l10n.systemSettingsFont),
                  _FontControl(value: state.fontFamily),
                  const SizedBox(height: AppSpacing.lg),
                  _SettingLabel(context.l10n.systemSettingsTextSize),
                  _TextScaleControl(value: state.textScale),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              _SettingsSection(
                icon: FontAwesomeIcons.language,
                badgeColor: Colors.teal.shade600,
                title: context.l10n.profileAppearanceLanguageLabel,
                subtitle: context.l10n.systemSettingsLanguageHint,
                contentPadding: EdgeInsets.zero,
                children: [_LanguageControl(value: state.locale)],
              ),
              const SizedBox(height: AppSpacing.xxl),
              _ResetSettingsButton(
                onPressed: () => context.read<ThemeBloc>().add(
                  const ThemeSettingsReset(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveThemePreviewCard extends StatelessWidget {
  const _LiveThemePreviewCard({required this.state});

  final ThemeState state;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;
    final modeLabel = switch (state.mode) {
      ThemeMode.system => context.l10n.profileThemeSystemDefault,
      ThemeMode.light => context.l10n.profileThemeLight,
      ThemeMode.dark => context.l10n.profileThemeDark,
    };
    final fontLabel = state.fontFamily == 'system'
        ? context.l10n.systemSettingsFontSystem
        : state.fontFamily;
    final localeLabel = switch (state.locale?.languageCode) {
      'ar' => 'العربية',
      'en' => 'English',
      _ => context.l10n.profileThemeSystemDefault,
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(
            alpha: isDark ? 0.36 : 0.65,
          ),
          width: AppBorderWidth.hairline,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: FaIcon(
              isDark ? FontAwesomeIcons.moon : FontAwesomeIcons.sun,
              size: AppIconSize.md,
              color: colorScheme.onPrimary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _PreviewChip(
                      icon: FontAwesomeIcons.palette,
                      label: modeLabel,
                    ),
                    _PreviewChip(
                      icon: FontAwesomeIcons.font,
                      label: fontLabel,
                    ),
                    _PreviewChip(
                      icon: FontAwesomeIcons.globe,
                      label: localeLabel,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({required this.icon, required this.label});

  final FaIconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(
          alpha: context.isDark ? 0.65 : 0.85,
        ),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.4),
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(icon, size: 11, color: colorScheme.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.icon,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
    required this.children,
    this.contentPadding = const EdgeInsets.all(AppSpacing.lg),
  });

  final FaIconData icon;
  final Color badgeColor;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: FaIcon(
                  icon,
                  size: 13,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.semanticColors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: isDark
                ? colorScheme.surfaceContainerLow
                : colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(
                alpha: isDark ? 0.36 : 0.65,
              ),
              width: AppBorderWidth.hairline,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: colorScheme.shadow.withValues(alpha: 0.035),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Padding(
            padding: contentPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingLabel extends StatelessWidget {
  const _SettingLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: context.textTheme.labelLarge?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ThemeModeControl extends StatelessWidget {
  const _ThemeModeControl({required this.value});

  final ThemeMode value;

  @override
  Widget build(BuildContext context) {
    return _OptionGrid<ThemeMode>(
      value: value,
      options: [
        _Option(
          ThemeMode.system,
          context.l10n.profileThemeSystemDefault,
          FontAwesomeIcons.circleHalfStroke,
        ),
        _Option(
          ThemeMode.light,
          context.l10n.profileThemeLight,
          FontAwesomeIcons.sun,
        ),
        _Option(
          ThemeMode.dark,
          context.l10n.profileThemeDark,
          FontAwesomeIcons.moon,
        ),
      ],
      onChanged: (value) =>
          context.read<ThemeBloc>().add(ThemeModeChanged(value)),
    );
  }
}

class _TextScaleControl extends StatelessWidget {
  const _TextScaleControl({required this.value});

  final AppTextScale value;

  @override
  Widget build(BuildContext context) {
    return _OptionGrid<AppTextScale>(
      value: value,
      columns: 2,
      options: [
        _Option(
          AppTextScale.system,
          context.l10n.profileThemeSystemDefault,
          FontAwesomeIcons.mobileScreen,
        ),
        _Option(
          AppTextScale.compact,
          context.l10n.systemSettingsTextCompact,
          FontAwesomeIcons.minus,
        ),
        _Option(
          AppTextScale.standard,
          context.l10n.systemSettingsTextStandard,
          FontAwesomeIcons.font,
        ),
        _Option(
          AppTextScale.large,
          context.l10n.systemSettingsTextLarge,
          FontAwesomeIcons.plus,
        ),
      ],
      onChanged: (value) =>
          context.read<ThemeBloc>().add(ThemeTextScaleChanged(value)),
    );
  }
}

class _Option<T> {
  const _Option(this.value, this.label, this.icon);
  final T value;
  final String label;
  final FaIconData icon;
}

class _OptionGrid<T> extends StatelessWidget {
  const _OptionGrid({
    required this.value,
    required this.options,
    required this.onChanged,
    this.columns = 3,
  });

  final T value;
  final List<_Option<T>> options;
  final ValueChanged<T> onChanged;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveColumns = constraints.maxWidth < 300 && columns > 2
            ? 2
            : columns;
        final width =
            (constraints.maxWidth - (AppSpacing.sm * (effectiveColumns - 1))) /
            effectiveColumns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in options)
              SizedBox(
                width: width,
                child: _OptionButton(
                  key: ValueKey('systemSetting-${option.value}'),
                  label: option.label,
                  icon: option.icon,
                  selected: value == option.value,
                  onTap: () => onChanged(option.value),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final FaIconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: isDark ? 0.22 : 0.1)
          : (isDark
                ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.45)
                : colorScheme.surfaceContainerLow),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: AppDurations.xfast,
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant.withValues(alpha: 0.5),
              width: selected ? 1.5 : AppBorderWidth.hairline,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.06),
                ),
                child: FaIcon(
                  icon,
                  size: 13,
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.textTheme.labelMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? colorScheme.primary : colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FontControl extends StatelessWidget {
  const _FontControl({required this.value});

  final String value;

  void _openPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => BlocProvider(
        create: (_) => FontCatalogCubit(loadGoogleFontsPage)..loadInitial(),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.84,
          child: FontPickerSheet(selected: value),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: isDark
          ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.45)
          : colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        key: const ValueKey('openFontLibrary'),
        onTap: () => _openPicker(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  'Aa',
                  style: context.textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value == 'system'
                          ? context.l10n.systemSettingsFontSystem
                          : value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.systemSettingsBrowseFonts,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.semanticColors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              FaIcon(
                isRtl
                    ? FontAwesomeIcons.chevronLeft
                    : FontAwesomeIcons.chevronRight,
                size: 13,
                color: context.semanticColors.mutedForeground,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageControl extends StatelessWidget {
  const _LanguageControl({required this.value});

  final Locale? value;

  @override
  Widget build(BuildContext context) {
    final options = <(Locale?, String, String, String)>[
      (
        null,
        context.l10n.profileThemeSystemDefault,
        context.l10n.systemSettingsLanguageSystemHint,
        'SYS',
      ),
      (const Locale('ar'), 'العربية', 'العربية', 'AR'),
      (const Locale('en'), 'English', 'English', 'EN'),
    ];
    return Column(
      children: [
        for (final (index, option) in options.indexed) ...[
          if (index > 0)
            Divider(
              height: 1,
              indent: 66,
              color: context.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          _SelectionTile(
            key: ValueKey('language-${option.$1?.languageCode ?? 'system'}'),
            badgeText: option.$4,
            title: option.$2,
            subtitle: option.$3,
            selected: value?.languageCode == option.$1?.languageCode,
            onTap: () => context.read<ThemeBloc>().add(
              ThemeLocaleChanged(option.$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    super.key,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String badgeText;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? colorScheme.primary.withValues(alpha: 0.14)
                    : colorScheme.onSurface.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                badgeText,
                style: context.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.bodyLarge?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.semanticColors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            AnimatedContainer(
              duration: AppDurations.xfast,
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? colorScheme.primary : Colors.transparent,
                border: Border.all(
                  color: selected ? colorScheme.primary : colorScheme.outline,
                  width: selected ? 1.5 : 1.2,
                ),
              ),
              child: selected
                  ? FaIcon(
                      FontAwesomeIcons.check,
                      size: 11,
                      color: colorScheme.onPrimary,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorControl extends StatelessWidget {
  const _ColorControl({required this.value});

  final FlexScheme value;

  static const schemes = <FlexScheme>[
    FlexScheme.bahamaBlue,
    FlexScheme.indigo,
    FlexScheme.green,
    FlexScheme.sakura,
    FlexScheme.mango,
    FlexScheme.material,
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final scheme in schemes)
          Semantics(
            button: true,
            selected: value == scheme,
            label: scheme.name,
            child: InkWell(
              key: ValueKey('color-${scheme.name}'),
              customBorder: const CircleBorder(),
              onTap: () => context.read<ThemeBloc>().add(
                ThemeSchemeChanged(scheme),
              ),
              child: AnimatedContainer(
                duration: AppDurations.xfast,
                width: 46,
                height: 46,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: value == scheme
                        ? _color(scheme)
                        : context.colorScheme.outlineVariant.withValues(
                            alpha: 0.7,
                          ),
                    width: value == scheme ? 2.2 : 1,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _color(scheme),
                    boxShadow: value == scheme
                        ? [
                            BoxShadow(
                              color: _color(scheme).withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: value == scheme
                      ? const Center(
                          child: FaIcon(
                            FontAwesomeIcons.check,
                            size: 13,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Color _color(FlexScheme scheme) => switch (scheme) {
    FlexScheme.bahamaBlue => const Color(0xFF006C84),
    FlexScheme.indigo => const Color(0xFF3F51B5),
    FlexScheme.green => const Color(0xFF2E7D32),
    FlexScheme.sakura => const Color(0xFFC2185B),
    FlexScheme.mango => const Color(0xFFEF6C00),
    _ => const Color(0xFF6750A4),
  };
}

class _ResetSettingsButton extends StatelessWidget {
  const _ResetSettingsButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return OutlinedButton.icon(
      key: const ValueKey('resetSystemSettings'),
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        foregroundColor: colorScheme.error,
        backgroundColor: colorScheme.error.withValues(
          alpha: isDark ? 0.10 : 0.05,
        ),
        side: BorderSide(
          color: colorScheme.error.withValues(alpha: 0.35),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      icon: const FaIcon(
        FontAwesomeIcons.arrowRotateLeft,
        size: AppIconSize.sm,
      ),
      label: Text(
        context.l10n.systemSettingsReset,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
