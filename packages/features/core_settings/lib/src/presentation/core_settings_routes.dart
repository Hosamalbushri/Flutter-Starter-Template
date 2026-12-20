import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import 'screens/companies_screen.dart';
import 'screens/core_settings_screen.dart';
import 'screens/dynamic_package_settings_screen.dart';

/// Canonical navigation paths owned by the `core_settings` feature.
abstract final class CoreSettingsRoutes {
  /// Stable GoRouter name for the feature root.
  static const name = 'feature-core-settings';

  /// The core_settings overview screen.
  static const root = '/core-settings';

  /// Companies & currencies management route name.
  static const companiesName = 'feature-core-settings-companies';

  /// Relative segment for companies management.
  static const companiesSegment = 'companies';

  /// Absolute location for companies management.
  static const companies = '$root/$companiesSegment';

  /// Dynamic package settings route name.
  static const packageName = 'feature-core-settings-package';

  /// Relative segment for dynamic package settings.
  static const packageSegment = 'package/:packageId';

  /// Builds the route location for a given [packageId].
  static String package(String packageId) => '$root/package/$packageId';
}

/// Hub card contributed by `feature_core_settings` to the Workspace Hub tab.
final FeatureHubEntry coreSettingsHubEntry = FeatureHubEntry(
  id: 'core_settings',
  icon: Icons.tune_outlined,
  titleBuilder: (context) => context.l10n.coreSettingsTitle,
  subtitleBuilder: (context) => context.l10n.coreSettingsSubtitle,
  routePath: CoreSettingsRoutes.root,
  order: 999,
);

/// The core_settings feature's routes, mounted by the host app.
List<RouteBase> get coreSettingsRoutes => [
  GoRoute(
    name: CoreSettingsRoutes.name,
    path: CoreSettingsRoutes.root,
    builder: (context, state) => const CoreSettingsScreen(),
    routes: [
      GoRoute(
        name: CoreSettingsRoutes.companiesName,
        path: CoreSettingsRoutes.companiesSegment,
        builder: (context, state) => const CompaniesScreen(),
      ),
      GoRoute(
        name: CoreSettingsRoutes.packageName,
        path: CoreSettingsRoutes.packageSegment,
        builder: (context, state) => DynamicPackageSettingsScreen(
          packageId: state.pathParameters['packageId']!,
        ),
      ),
    ],
  ),
];
