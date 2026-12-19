import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import 'bloc/wallet_statements_bloc.dart';
import 'screens/account_statement_detail_screen.dart';
import 'screens/wallet_statements_screen.dart';

/// Canonical navigation paths owned by the wallet_statements feature.
abstract final class WalletStatementsRoutes {
  static const name = 'feature-wallet-statements';
  static const root = '/wallet-statements';

  static const detailsName = 'feature-wallet-statements-details';
  static const detailsSegment = 'details';
  static const details = '$root/$detailsSegment';
}

/// Extra payload passed when navigating to [WalletStatementsRoutes.details].
class WalletStatementDetailsExtra {
  const WalletStatementDetailsExtra({
    required this.statement,
    required this.bloc,
  });

  final AccountStatement statement;
  final WalletStatementsBloc bloc;
}

/// Hub card contributed by the wallet_statements feature to the Workspace Hub tab.
final FeatureHubEntry walletStatementsHubEntry = FeatureHubEntry(
  id: 'wallet_statements',
  icon: Icons.account_balance_wallet_outlined,
  titleBuilder: (context) => context.l10n.walletStatementsTitle,
  routePath: WalletStatementsRoutes.root,
  order: 45,
);

/// The wallet_statements feature's routes, mounted by the host app.
List<RouteBase> get walletStatementsRoutes => [
  GoRoute(
    name: WalletStatementsRoutes.name,
    path: WalletStatementsRoutes.root,
    builder: (context, state) => const WalletStatementsScreen(),
    routes: [
      GoRoute(
        name: WalletStatementsRoutes.detailsName,
        path: WalletStatementsRoutes.detailsSegment,
        builder: (context, state) {
          final extra = state.extra;
          if (extra is WalletStatementDetailsExtra) {
            return BlocProvider.value(
              value: extra.bloc,
              child: AccountStatementDetailScreen(statement: extra.statement),
            );
          }
          return const WalletStatementsScreen();
        },
      ),
    ],
  ),
];
