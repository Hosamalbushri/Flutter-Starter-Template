import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import '../../locator.dart';
import '../bloc/package_settings_cubit.dart';
import '../core_settings_routes.dart';

/// Overview screen for Core Settings: displays Companies & Currencies plus
/// any dynamic package settings sections registered in `core_settings`.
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
    return AppScaffold(
      title: l10n.coreSettingsTitle,
      body: BlocBuilder<PackageSettingsCubit, PackageSettingsState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppCard(
                onTap: () => context.push(CoreSettingsRoutes.companies),
                child: Row(
                  children: [
                    const Icon(Icons.business_outlined),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.coreSettingsCompaniesSection,
                            style: AppTypography.cardTitle(context.textTheme),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            l10n.coreSettingsCompaniesDesc,
                            style: AppTypography.body(context.textTheme),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
              for (final section in state.sections) ...[
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  onTap: () => context.push(
                    CoreSettingsRoutes.package(section.packageId),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.tune_outlined),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              section.title,
                              style: AppTypography.cardTitle(context.textTheme),
                            ),
                            if (section.subtitle case final sub?
                                when sub.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                sub,
                                style: AppTypography.body(context.textTheme),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
