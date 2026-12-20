import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_contracts/shared_contracts.dart';

import 'entitlements_scope.dart';
import 'feature_gate.dart';
import 'session_scope.dart';

/// Shows a modal bottom sheet listing all signed-in accounts so the user can
/// switch between them, sign out of one, or add a new account.
Future<void> showAccountSwitcherSheet(
  BuildContext context, {
  required String title,
  required String activeLabel,
  required String addAccountLabel,
  required String removeTooltip,
  required String confirmSignOutTitle,
  required String confirmSignOutMessage,
  required String confirmSignOutLabel,
  required String cancelLabel,
  required VoidCallback onAddAccount,
  VoidCallback? onUpgradeTap,
  String limitReachedTitle = 'Limit reached',
  String limitReachedMessage =
      'Free plan allows up to 2 accounts. Upgrade to add more.',
  String upgradeLabel = 'Upgrade',
}) {
  final session = SessionScope.maybeOf(context);
  if (session == null) return Future<void>.value();

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _AccountSwitcherContent(
      session: session,
      entitlements: EntitlementsScope.maybeOf(context),
      title: title,
      activeLabel: activeLabel,
      addAccountLabel: addAccountLabel,
      removeTooltip: removeTooltip,
      confirmSignOutTitle: confirmSignOutTitle,
      confirmSignOutMessage: confirmSignOutMessage,
      confirmSignOutLabel: confirmSignOutLabel,
      cancelLabel: cancelLabel,
      onAddAccount: () {
        Navigator.of(sheetContext).pop();
        onAddAccount();
      },
      onLimitReached: () {
        Navigator.of(sheetContext).pop();
        if (!context.mounted) return;
        showEntitlementLimitSheet(
          context,
          title: limitReachedTitle,
          message: limitReachedMessage,
          upgradeLabel: upgradeLabel,
          cancelLabel: cancelLabel,
          onUpgradeTap: onUpgradeTap,
        );
      },
    ),
  );
}

class _AccountSwitcherContent extends StatelessWidget {
  const _AccountSwitcherContent({
    required this.session,
    required this.entitlements,
    required this.title,
    required this.activeLabel,
    required this.addAccountLabel,
    required this.removeTooltip,
    required this.confirmSignOutTitle,
    required this.confirmSignOutMessage,
    required this.confirmSignOutLabel,
    required this.cancelLabel,
    required this.onAddAccount,
    required this.onLimitReached,
  });

  final Session session;
  final EntitlementsReader? entitlements;
  final String title;
  final String activeLabel;
  final String addAccountLabel;
  final String removeTooltip;
  final String confirmSignOutTitle;
  final String confirmSignOutMessage;
  final String confirmSignOutLabel;
  final String cancelLabel;
  final VoidCallback onAddAccount;
  final VoidCallback onLimitReached;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final listenables = <Listenable>[
      session,
      ?entitlements,
    ];

    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge(listenables),
        builder: (context, _) {
          final accounts = session.accounts;
          final currentId = session.currentUser?.id;
          final canAddAccount =
              entitlements == null ||
              entitlements!.canAddAccount(accounts.length);

          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: accounts.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final account = accounts[index];
                      final isActive = account.id == currentId;
                      final initial = account.username.isNotEmpty
                          ? account.username[0].toUpperCase()
                          : '?';

                      return ListTile(
                        key: ValueKey('accountSwitcherItem-${account.id}'),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          side: isActive
                              ? BorderSide(color: colorScheme.primary)
                              : BorderSide(
                                  color: colorScheme.outlineVariant.withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                        ),
                        tileColor: isActive
                            ? colorScheme.primaryContainer.withValues(
                                alpha: 0.28,
                              )
                            : colorScheme.surfaceContainerLowest,
                        leading: CircleAvatar(
                          backgroundColor: isActive
                              ? colorScheme.primary
                              : colorScheme.surfaceContainerHigh,
                          child: Text(
                            initial,
                            style: TextStyle(
                              color: isActive
                                  ? colorScheme.onPrimary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          account.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: isActive
                            ? Text(
                                activeLabel,
                                style: TextStyle(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : null,
                        trailing: IconButton(
                          key: ValueKey('accountSwitcherRemove-${account.id}'),
                          tooltip: removeTooltip,
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AppConfirmDialog(
                                title: confirmSignOutTitle,
                                message:
                                    '$confirmSignOutMessage (${account.username})',
                                confirmLabel: confirmSignOutLabel,
                                cancelLabel: cancelLabel,
                                onConfirm: () =>
                                    Navigator.of(dialogContext).pop(true),
                                onCancel: () =>
                                    Navigator.of(dialogContext).pop(false),
                              ),
                            );
                            if (confirmed == true && context.mounted) {
                              Navigator.of(context).pop();
                              session.signOutAccount(account.id);
                            }
                          },
                          icon: FaIcon(
                            FontAwesomeIcons.arrowRightFromBracket,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        onTap: isActive
                            ? () => Navigator.of(context).pop()
                            : () async {
                                Navigator.of(context).pop();
                                await session.switchAccount(account.id);
                              },
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  key: const ValueKey('accountSwitcherAddButton'),
                  onPressed: canAddAccount ? onAddAccount : onLimitReached,
                  icon: FaIcon(
                    canAddAccount
                        ? FontAwesomeIcons.userPlus
                        : FontAwesomeIcons.lock,
                    size: 16,
                  ),
                  label: Text(addAccountLabel),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
