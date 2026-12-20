part of 'profile_widgets.dart';

/// App-level security (App Lock) and subscription/activation tiles.
///
/// Kept outside `fst:auth` so both local-only and authenticated apps expose
/// App Lock and Activation settings.
class _SecurityAndPlanCard extends StatelessWidget {
  const _SecurityAndPlanCard();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActivationTile(),
        _SettingsDivider(),
        _AppLockTile(),
      ],
    );
  }
}

class _ActivationTile extends StatelessWidget {
  const _ActivationTile();

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final l10n = context.l10n;
    final entitlements = EntitlementsScope.maybeOf(context);

    String planLabel(SubscriptionPlan plan) => switch (plan) {
      SubscriptionPlan.free => l10n.activationPlanFree,
      SubscriptionPlan.pro => l10n.activationPlanPro,
      SubscriptionPlan.enterprise => l10n.activationPlanEnterprise,
    };

    Widget buildTile(SubscriptionPlan plan) => ProfileSettingsTile(
      key: const ValueKey('profileActivationTile'),
      icon: FontAwesomeIcons.crown,
      badgeColor: context.semanticColors.warning,
      title: l10n.activationTitle,
      subtitle: '${l10n.activationCurrentPlan}: ${planLabel(plan)}',
      trailing: FaIcon(
        isRtl ? FontAwesomeIcons.chevronLeft : FontAwesomeIcons.chevronRight,
        size: 14,
        color: context.semanticColors.mutedForeground,
      ),
      onTap: () => context.push<void>('/activation'),
    );

    if (entitlements == null) return buildTile(SubscriptionPlan.free);

    return ListenableBuilder(
      listenable: entitlements,
      builder: (context, _) => buildTile(entitlements.currentPlan),
    );
  }
}

class _AppLockTile extends StatelessWidget {
  const _AppLockTile();

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final l10n = context.l10n;
    final hasStore = GetIt.instance.isRegistered<AppLockStore>();

    Widget buildTile({required bool enabled}) => ProfileSettingsTile(
      key: const ValueKey('profileAppLockTile'),
      icon: FontAwesomeIcons.lock,
      badgeColor: context.semanticColors.warning,
      title: l10n.appLockTitle,
      subtitle: hasStore
          ? (enabled ? l10n.appLockEnabledBadge : l10n.appLockDisabledBadge)
          : l10n.appLockSubtitle,
      trailing: FaIcon(
        isRtl ? FontAwesomeIcons.chevronLeft : FontAwesomeIcons.chevronRight,
        size: 14,
        color: context.semanticColors.mutedForeground,
      ),
      onTap: () => context.push<void>('/profile/app-lock'),
    );

    if (!hasStore) return buildTile(enabled: false);

    final store = GetIt.instance<AppLockStore>();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => buildTile(enabled: store.isEnabled),
    );
  }
}
