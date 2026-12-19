part of 'profile_widgets.dart';

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActivationTile(),
        _SettingsDivider(),
        _SwitchAccountTile(),
        _SettingsDivider(),
        _AppLockTile(),
        _SettingsDivider(),
        _ChangePasswordTile(),
        _SettingsDivider(),
        _DeleteAccountTile(),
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

class _SwitchAccountTile extends StatelessWidget {
  const _SwitchAccountTile();

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final session = SessionScope.maybeOf(context);
    final count = session?.accounts.length ?? 0;
    return ProfileSettingsTile(
      icon: FontAwesomeIcons.users,
      title: context.l10n.accountsSwitchAction,
      subtitle: count > 1
          ? '${context.l10n.accountsSwitchSubtitle} ($count)'
          : context.l10n.accountsSwitchSubtitle,
      trailing: FaIcon(
        isRtl ? FontAwesomeIcons.chevronLeft : FontAwesomeIcons.chevronRight,
        size: 14,
        color: context.semanticColors.mutedForeground,
      ),
      onTap: () => showAccountSwitcherSheet(
        context,
        title: context.l10n.accountsSwitchTitle,
        activeLabel: context.l10n.accountsActiveBadge,
        addAccountLabel: context.l10n.accountsAddAction,
        removeTooltip: context.l10n.accountsRemoveAction,
        confirmSignOutTitle: context.l10n.commonSignOut,
        confirmSignOutMessage: context.l10n.profileSignOutConfirmMessage,
        confirmSignOutLabel: context.l10n.commonSignOut,
        cancelLabel: context.l10n.commonCancel,
        onAddAccount: () => context.push<void>('/login?mode=add'),
        limitReachedTitle: context.l10n.activationUsageLimits,
        limitReachedMessage: context.l10n.activationMultiAccountLimit(
          EntitlementsGuard.freeMaxAccounts,
        ),
        upgradeLabel: context.l10n.activationUpgradeButton,
        onUpgradeTap: () => context.push<void>('/activation'),
      ),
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

class _ChangePasswordTile extends StatelessWidget {
  const _ChangePasswordTile();

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return ProfileSettingsTile(
      icon: FontAwesomeIcons.key,
      badgeColor: context.colorScheme.primary,
      title: context.l10n.profileChangePassword,
      subtitle: context.l10n.profileChangePasswordSubtitle,
      trailing: FaIcon(
        isRtl ? FontAwesomeIcons.chevronLeft : FontAwesomeIcons.chevronRight,
        size: 14,
        color: context.semanticColors.mutedForeground,
      ),
      onTap: () {
        context.push<void>('/profile/change-password');
      },
    );
  }
}

class _DeleteAccountTile extends StatelessWidget {
  const _DeleteAccountTile();

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return BlocBuilder<DeleteAccountCubit, DeleteAccountState>(
      builder: (context, state) {
        final isSubmitting = state is DeleteAccountSubmitting;
        return ProfileSettingsTile(
          icon: FontAwesomeIcons.trash,
          title: context.l10n.profileDeleteAccount,
          subtitle: context.l10n.profileDeleteAccountSubtitle,
          isDestructive: true,
          trailing: isSubmitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : FaIcon(
                  isRtl
                      ? FontAwesomeIcons.chevronLeft
                      : FontAwesomeIcons.chevronRight,
                  size: 14,
                  color: error.withValues(alpha: 0.65),
                ),
          onTap: isSubmitting ? null : () => _confirmAndDelete(context),
        );
      },
    );
  }

  Future<void> _confirmAndDelete(BuildContext context) async {
    final username = SessionScope.of(context).currentUser?.username;
    if (username == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(username: username),
    );
    if (confirmed == true && context.mounted) {
      await context.read<DeleteAccountCubit>().submit();
    }
  }
}

/// Confirmation dialog that requires the user to type their username before
/// the destructive delete button becomes enabled.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.username});

  final String username;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canDelete = _controller.text.trim() == widget.username;
    return AppConfirmDialog(
      title: l10n.profileDeleteAccountDialogTitle,
      message: l10n.profileDeleteAccountDialogMessage,
      confirmLabel: l10n.commonDelete,
      cancelLabel: l10n.commonCancel,
      confirmEnabled: canDelete,
      onConfirm: () => Navigator.of(context).pop(true),
      onCancel: () => Navigator.of(context).pop(false),
      content: AppTextField(
        controller: _controller,
        label: l10n.profileDeleteAccountConfirmLabel(widget.username),
        autofocus: true,
        onChanged: (_) => setState(() {}),
      ),
    );
  }
}
