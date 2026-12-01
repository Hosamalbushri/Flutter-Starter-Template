import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import 'screens/document_center_details_screen.dart';
import 'screens/document_center_screen.dart';

/// Canonical navigation paths owned by the document_center feature.
abstract final class DocumentCenterRoutes {
  /// Stable GoRouter name for the feature root.
  static const name = 'feature-document-center';

  /// The document_center screen.
  static const root = '/document-center';

  /// Stable GoRouter name for the nested details page.
  static const detailsName = 'feature-document-center-details';

  /// Relative path mounted below the feature root.
  static const detailsSegment = 'details';

  /// Absolute location for imperative navigation and deep links.
  static const details = '$root/$detailsSegment';
}

/// Hub card contributed by the document_center feature to the Workspace Hub tab.
final FeatureHubEntry documentCenterHubEntry = FeatureHubEntry(
  id: 'document_center',
  icon: Icons.description_outlined,
  titleBuilder: (context) => context.l10n.documentCenterTitle,
  routePath: DocumentCenterRoutes.root,
  order: 40,
);

/// The document_center feature's routes, mounted by the host app.
List<RouteBase> get documentCenterRoutes => [
  GoRoute(
    name: DocumentCenterRoutes.name,
    path: DocumentCenterRoutes.root,
    builder: (context, state) => const DocumentCenterScreen(),
    routes: [
      GoRoute(
        name: DocumentCenterRoutes.detailsName,
        path: DocumentCenterRoutes.detailsSegment,
        builder: (context, state) => const DocumentCenterDetailsScreen(),
      ),
    ],
  ),
];
