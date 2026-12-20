import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import '../../locator.dart';
import '../bloc/package_settings_cubit.dart';
import '../core_settings_routes.dart';

/// Overview screen for Core Settings: displays Companies & Currencies plus
/// any dynamic package settings sections registered in `core_settings`, styled
/// to match `SystemSettingsScreen` and `app_ui`.
class CoreSettingsScreen extends StatelessWidget {
  /// Creates a [CoreSettingsScreen].
  const CoreSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PackageSettingsCubit>(
      create: (_) => getIt<PackageSettingsCubit>()..loadSections(),
      child: const _CoreSettingsView(),
    );
  }
}

class _CoreSettingsView extends StatelessWidget {
  const _CoreSettingsView();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final colorScheme = context.colorScheme;

    return AppScaffold(
      title: l10n.coreSettingsTitle,
      subtitle: l10n.coreSettingsSubtitle,
      padding: EdgeInsets.zero,
      body: AppPageLayout.settings(
        child: BlocBuilder<PackageSettingsCubit, PackageSettingsState>(
          builder: (context, state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettingsEntryCard(
                  icon: FontAwesomeIcons.building,
                  badgeColor: colorScheme.primary,
                  title: l10n.coreSettingsCompaniesSection,
                  subtitle: l10n.coreSettingsCompaniesDesc,
                  onTap: () => context.push(CoreSettingsRoutes.companies),
                ),
                if (state.sections.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  for (var i = 0; i < state.sections.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.md),
                    _SettingsEntryCard(
                      icon: FontAwesomeIcons.sliders,
                      badgeColor: colorScheme.tertiary,
                      title: state.sections[i].resolveTitle(lang),
                      subtitle: state.sections[i].resolveSubtitle(lang),
                      onTap: () => context.push(
                        CoreSettingsRoutes.package(
                          state.sections[i].packageId,
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SettingsEntryCard extends StatelessWidget {
  const _SettingsEntryCard({
    required this.icon,
    required this.badgeColor,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final FaIconData icon;
  final Color badgeColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            alignment: Alignment.center,
            child: FaIcon(icon, size: AppIconSize.md, color: badgeColor),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.cardTitle(context.textTheme)),
                if (subtitle case final sub? when sub.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    sub,
                    style: AppTypography.secondaryBody(
                      context.textTheme,
                    )?.copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          FaIcon(
            isRtl
                ? FontAwesomeIcons.chevronLeft
                : FontAwesomeIcons.chevronRight,
            size: AppIconSize.sm,
            color: context.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
