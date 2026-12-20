import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';

/// Empty-by-default composable body for `HomeScreen`.
///
/// Feature packages inject arbitrary widgets through [HomeWidgetEntry] without
/// coupling `feature_home` to any specific feature routes or blocs.
class HomeBody extends StatelessWidget {
  const HomeBody({super.key, this.widgets = const []});

  static const double _contentMaxWidth = 720;
  static const double _bottomInset = 112;

  final List<HomeWidgetEntry> widgets;

  @override
  Widget build(BuildContext context) {
    final visible =
        widgets
            .where((entry) => entry.isVisible?.call(context) ?? true)
            .toList()
          ..sort((a, b) => a.order.compareTo(b.order));

    final appBarActions = visible
        .where((e) => e.slot == HomeWidgetSlot.appBarAction)
        .toList(growable: false);
    final topBanners = visible
        .where((e) => e.slot == HomeWidgetSlot.topBanner)
        .toList(growable: false);
    final quickActions = visible
        .where((e) => e.slot == HomeWidgetSlot.quickActions)
        .toList(growable: false);
    final bodyItems = visible
        .where((e) => e.slot == HomeWidgetSlot.body)
        .toList(growable: false);
    final bottomItems = visible
        .where((e) => e.slot == HomeWidgetSlot.bottom)
        .toList(growable: false);
    final hasBodyContent =
        topBanners.isNotEmpty ||
        quickActions.isNotEmpty ||
        bodyItems.isNotEmpty ||
        bottomItems.isNotEmpty;

    final session = SessionScope.maybeOf(context);
    final username = session?.currentUser?.username;
    final identityName = username == null || username.trim().isEmpty
        ? context.l10n.homeAppBarTitle
        : username.trim();
    final identityInitial = identityName.characters.first.toUpperCase();

    return AppScaffold(
      appBar: AppTopBar(
        title: context.l10n.loginHeadline,
        subtitle: identityName,
        variant: AppTopBarVariant.dashboard,
        profileAvatar: GestureDetector(
          key: const ValueKey('home-dashboard-identity'),
          onTap: () {
            if (session == null) {
              GoRouter.maybeOf(context)?.go('/profile');
              return;
            }
            showAccountSwitcherSheet(
              context,
              title: context.l10n.accountsSwitchTitle,
              activeLabel: context.l10n.accountsActiveBadge,
              addAccountLabel: context.l10n.accountsAddAction,
              removeTooltip: context.l10n.accountsRemoveAction,
              confirmSignOutTitle: context.l10n.commonSignOut,
              confirmSignOutMessage: context.l10n.profileSignOutConfirmMessage,
              confirmSignOutLabel: context.l10n.commonSignOut,
              cancelLabel: context.l10n.commonCancel,
              onAddAccount: () => context.push('/login?mode=add'),
              limitReachedTitle: context.l10n.activationUsageLimits,
              limitReachedMessage: context.l10n.activationMultiAccountLimit(
                EntitlementsGuard.freeMaxAccounts,
              ),
              upgradeLabel: context.l10n.activationUpgradeButton,
              onUpgradeTap: () => context.push('/activation'),
            );
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colorScheme.primary,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Center(
              child: Text(
                identityInitial,
                style: context.textTheme.titleLarge?.copyWith(
                  color: context.colorScheme.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        actions: [
          for (final entry in appBarActions)
            KeyedSubtree(
              key: ValueKey('home-appbar-${entry.id}'),
              child: entry.builder(context),
            ),
        ],
      ),
      padding: EdgeInsets.zero,
      backgroundColor: context.colorScheme.surfaceContainerLow,
      body: !hasBodyContent
          ? Center(
              child: AppEmptyView(
                icon: FontAwesomeIcons.layerGroup,
                message: context.l10n.homeAppBarTitle,
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                _bottomInset,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in topBanners) ...[
                        KeyedSubtree(
                          key: ValueKey('home-widget-${entry.id}'),
                          child: entry.builder(context),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (quickActions.isNotEmpty) ...[
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final entry in quickActions)
                              KeyedSubtree(
                                key: ValueKey('home-widget-${entry.id}'),
                                child: entry.builder(context),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      for (final entry in bodyItems) ...[
                        KeyedSubtree(
                          key: ValueKey('home-widget-${entry.id}'),
                          child: entry.builder(context),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      for (final entry in bottomItems) ...[
                        KeyedSubtree(
                          key: ValueKey('home-widget-${entry.id}'),
                          child: entry.builder(context),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
