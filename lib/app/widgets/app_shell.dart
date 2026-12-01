import 'dart:async';

import 'package:app_ui/app_ui.dart';
// fst:feature:notifications:start
import 'package:feature_notifications/feature_notifications.dart';
// fst:feature:notifications:end
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

// fst:feature:notifications:start
import '../di/injection.dart';
// fst:feature:notifications:end

/// Hosts the persistent adaptive navigation around the authenticated branches.
///
/// Renders an [AppAdaptiveScaffold] whose body is the [navigationShell] (the
/// indexed stack of branch navigators), so each destination keeps its own
/// navigation stack.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
    this.exitApplication,
    this.hideBottomNavigation = false,
  });

  final StatefulNavigationShell navigationShell;
  final Future<void> Function()? exitApplication;
  final bool hideBottomNavigation;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _exitDialogVisible = false;
  final _tabRefreshController = StreamController<AppShellTab>.broadcast();

  // fst:feature:notifications:start
  @override
  void initState() {
    super.initState();
    // Fetch notifications on app start so the badge can be shown immediately
    // if there are unread notifications.
    getIt<NotificationsBloc>().add(const NotificationsLoadRequested());
  }
  // fst:feature:notifications:end

  @override
  void dispose() {
    _tabRefreshController.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final destinations = [
      AppDestination(
        icon: FontAwesomeIcons.house,
        selectedIcon: FontAwesomeIcons.solidHouse,
        label: l10n.navHome,
      ),
      AppDestination(
        icon: FontAwesomeIcons.tableCellsLarge,
        selectedIcon: FontAwesomeIcons.tableCellsLarge,
        label: isAr ? 'الخدمات' : 'Workspace',
      ),
      AppDestination(
        icon: FontAwesomeIcons.user,
        selectedIcon: FontAwesomeIcons.solidUser,
        label: l10n.navProfile,
      ),
    ];

    final tabs = [
      AppShellTab.home,
      AppShellTab.secondary,
      AppShellTab.profile,
    ];

    final router = GoRouter.of(context);
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, child) => PopScope<Object?>(
        canPop: router.canPop(),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _handleRootBack();
        },
        child: child!,
      ),
      child: AppAdaptiveScaffold(
        destinations: destinations,
        selectedIndex: widget.navigationShell.currentIndex,
        hideBottomNavigation: widget.hideBottomNavigation,
        onDestinationSelected: (index) {
          widget.navigationShell.goBranch(
            index,
            initialLocation: index == widget.navigationShell.currentIndex,
          );
          if (index >= 0 && index < tabs.length) {
            _tabRefreshController.add(tabs[index]);
          }
        },
        body: AppTabRefreshScope(
          onTabSelected: _tabRefreshController.stream,
          child: NotificationListener<NavigationNotification>(
            // Keep child branch Navigators from overriding the root shell's
            // PopScope(canPop: false) disposition on Android predictive back.
            onNotification: (_) => true,
            child: widget.navigationShell,
          ),
        ),
      ),
    );
  }

  Future<void> _handleRootBack() async {
    if (_exitDialogVisible || !mounted) return;
    _exitDialogVisible = true;
    final l10n = context.l10n;
    final shouldExit = await AppConfirmDialog.show(
      context,
      title: l10n.exitAppTitle,
      message: l10n.exitAppMessage,
      confirmLabel: l10n.exitAppConfirm,
      cancelLabel: l10n.commonCancel,
    );
    _exitDialogVisible = false;
    if (!mounted || !shouldExit) return;
    await (widget.exitApplication ?? SystemNavigator.pop)();
  }
}
