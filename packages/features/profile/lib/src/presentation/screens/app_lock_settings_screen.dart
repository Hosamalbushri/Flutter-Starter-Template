import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get_it/get_it.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:storage/storage.dart';

import '../widgets/profile_widgets.dart';

/// Dedicated settings page for configuring App Lock (passcode, biometric
/// unlock, auto-lock timeout, and immediate lock).
class AppLockSettingsScreen extends StatefulWidget {
  const AppLockSettingsScreen({super.key});

  @override
  State<AppLockSettingsScreen> createState() => _AppLockSettingsScreenState();
}

class _AppLockSettingsScreenState extends State<AppLockSettingsScreen> {

  AppLockStrings _lockStrings(BuildContext context) {
    final l10n = context.l10n;
    return AppLockStrings(
      title: l10n.appLockTitle,
      enterPasscode: l10n.appLockEnterPasscode,
      setPasscode: l10n.appLockSetPasscode,
      confirmPasscode: l10n.appLockConfirmPasscode,
      currentPasscode: l10n.appLockCurrentPasscode,
      mismatchError: l10n.appLockMismatch,
      wrongPasscodeError: l10n.appLockWrongPasscode,
      lockedOutMessage: l10n.appLockLockedOut,
      cancelLabel: l10n.commonCancel,
    );
  }

  String _timeoutLabel(BuildContext context, Duration timeout) {
    final l10n = context.l10n;
    return switch (timeout.inSeconds) {
      0 => l10n.appLockTimeoutImmediate,
      60 => l10n.appLockTimeout1Min,
      300 => l10n.appLockTimeout5Min,
      900 => l10n.appLockTimeout15Min,
      _ => l10n.appLockTimeoutImmediate,
    };
  }

  Future<void> _toggleLock(AppLockStore store, bool enable) async {
    final strings = _lockStrings(context);
    if (enable) {
      final pin = await showSetPasscodeFlow(context, strings: strings);
      if (pin != null) {
        await store.setPasscode(pin);
      }
    } else {
      final verified = await showVerifyPasscodeFlow(
        context,
        strings: strings,
        onVerify: store.verifyPasscode,
      );
      if (verified) {
        await store.disable();
      }
    }
  }

  Future<void> _changePasscode(AppLockStore store) async {
    final strings = _lockStrings(context);
    final verified = await showVerifyPasscodeFlow(
      context,
      strings: strings,
      onVerify: store.verifyPasscode,
    );
    if (!verified || !mounted) return;
    final newPin = await showSetPasscodeFlow(context, strings: strings);
    if (newPin != null) {
      await store.setPasscode(newPin);
    }
  }

  Future<void> _pickTimeout(AppLockStore store) async {
    final selected = await showModalBottomSheet<Duration>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final d in const [
              Duration.zero,
              Duration(minutes: 1),
              Duration(minutes: 5),
              Duration(minutes: 15),
            ])
              ListTile(
                title: Text(_timeoutLabel(context, d)),
                trailing: store.timeoutDuration == d
                    ? const FaIcon(FontAwesomeIcons.check, size: 16)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(d),
              ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await store.setTimeout(selected);
    }
  }

  Future<void> _toggleBiometrics(AppLockStore store, bool next) async {
    if (!next) {
      await store.setBiometricEnabled(enabled: false);
      return;
    }
    final l10n = context.l10n;
    final reason = l10n.appLockBiometricsReason;
    final supported = await store.canUseBiometrics();
    if (!supported) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${l10n.appLockBiometricsTitle}: '
              '${l10n.appLockBiometricsSubtitle}',
            ),
          ),
        );
      }
      return;
    }
    await store.setBiometricEnabled(enabled: true);
    final verified = await store.authenticateWithBiometrics(
      localizedReason: reason,
    );
    if (!verified) {
      await store.setBiometricEnabled(enabled: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    if (!GetIt.instance.isRegistered<AppLockStore>()) {
      return AppScaffold(
        title: l10n.appLockTitle,
        body: const SizedBox.shrink(),
      );
    }

    final store = GetIt.instance<AppLockStore>();
    return AppScaffold(
      title: l10n.appLockTitle,
      subtitle: l10n.appLockSubtitle,
      padding: EdgeInsets.zero,
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final enabled = store.isEnabled;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.58,
                            ),
                            width: AppBorderWidth.hairline,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ProfileSettingsTile(
                              icon: FontAwesomeIcons.lock,
                              title: l10n.appLockTitle,
                              subtitle: l10n.appLockSubtitle,
                              trailing: Switch(
                                key: const ValueKey('appLockSettingsSwitch'),
                                value: enabled,
                                onChanged: (next) => _toggleLock(store, next),
                              ),
                              onTap: () => _toggleLock(store, !enabled),
                            ),
                            if (enabled) ...[
                              const Divider(height: 1),
                              ProfileSettingsTile(
                                icon: FontAwesomeIcons.fingerprint,
                                title: l10n.appLockBiometricsTitle,
                                subtitle: l10n.appLockBiometricsSubtitle,
                                trailing: Switch(
                                  key: const ValueKey(
                                    'appLockBiometricSwitch',
                                  ),
                                  value: store.isBiometricEnabled,
                                  onChanged: (next) =>
                                      _toggleBiometrics(store, next),
                                ),
                                onTap: () => _toggleBiometrics(
                                  store,
                                  !store.isBiometricEnabled,
                                ),
                              ),
                              const Divider(height: 1),
                              ProfileSettingsTile(
                                icon: FontAwesomeIcons.key,
                                title: l10n.appLockChangePasscode,
                                onTap: () => _changePasscode(store),
                              ),
                              const Divider(height: 1),
                              ProfileSettingsTile(
                                icon: FontAwesomeIcons.clock,
                                title: l10n.appLockAutoLockTitle,
                                subtitle: _timeoutLabel(
                                  context,
                                  store.timeoutDuration,
                                ),
                                onTap: () => _pickTimeout(store),
                              ),
                              const Divider(height: 1),
                              ProfileSettingsTile(
                                icon: FontAwesomeIcons.shieldHalved,
                                title: l10n.appLockLockNow,
                                onTap: store.lock,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
