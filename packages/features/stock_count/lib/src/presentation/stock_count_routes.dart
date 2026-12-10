import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import 'screens/stock_count_session_screen.dart';
import 'screens/stock_sessions_list_screen.dart';

/// Canonical navigation paths owned by the `stock_count` feature.
abstract final class StockCountRoutes {
  static const name = 'feature-stock-count';
  static const root = '/stock-count';
  static const sessionName = 'feature-stock-count-session';
  static const sessionPattern = '/stock-count/:id';

  static String session(String id) => '/stock-count/$id';
}

/// Hub card contributed by `feature_stock_count` to the Workspace Hub tab.
final FeatureHubEntry stockCountHubEntry = FeatureHubEntry(
  id: 'stock_count',
  icon: Icons.inventory_2_outlined,
  titleBuilder: (context) => context.l10n.stockCountTitle,
  subtitleBuilder: (context) => context.l10n.stockCountSubtitle,
  routePath: StockCountRoutes.root,
  order: 25,
);

/// Non-shell routes mounted by the host app.
List<RouteBase> get stockCountRoutes => [
  GoRoute(
    name: StockCountRoutes.name,
    path: StockCountRoutes.root,
    builder: (context, state) => const StockSessionsListScreen(),
  ),
  GoRoute(
    name: StockCountRoutes.sessionName,
    path: StockCountRoutes.sessionPattern,
    builder: (context, state) =>
        StockCountSessionScreen(sessionId: state.pathParameters['id']!),
  ),
];
