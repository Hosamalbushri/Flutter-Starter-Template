part of 'profile_widgets.dart';

class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        final locale = state.locale?.languageCode == 'ar'
            ? 'العربية'
            : state.locale?.languageCode == 'en'
            ? 'English'
            : context.l10n.profileThemeSystemDefault;
        return ProfileSettingsTile(
          key: const ValueKey('openSystemSettings'),
          icon: FontAwesomeIcons.wandMagicSparkles,
          badgeColor: context.colorScheme.tertiary,
          title: context.l10n.systemSettingsOpen,
          subtitle:
              '${_themeLabel(context, state.mode)} · $locale · '
              '${_fontLabel(context, state.fontFamily)}',
          trailing: FaIcon(
            Directionality.of(context) == TextDirection.rtl
                ? FontAwesomeIcons.chevronLeft
                : FontAwesomeIcons.chevronRight,
            size: 14,
            color: context.semanticColors.mutedForeground,
          ),
          onTap: () => context.push('/profile/system-settings'),
        );
      },
    );
  }

  String _themeLabel(BuildContext context, ThemeMode mode) => switch (mode) {
    ThemeMode.system => context.l10n.profileThemeSystemDefault,
    ThemeMode.light => context.l10n.profileThemeLight,
    ThemeMode.dark => context.l10n.profileThemeDark,
  };

  String _fontLabel(BuildContext context, String font) =>
      font == 'system' ? context.l10n.systemSettingsFontSystem : font;
}
