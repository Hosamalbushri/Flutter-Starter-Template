import 'dart:async';
import 'dart:math' as math;

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

/// Localized strings for [AppLockGate] and passcode setup dialogs.
@immutable
class AppLockStrings {
  const AppLockStrings({
    required this.title,
    required this.enterPasscode,
    required this.setPasscode,
    required this.confirmPasscode,
    required this.currentPasscode,
    required this.mismatchError,
    required this.wrongPasscodeError,
    required this.lockedOutMessage,
    required this.cancelLabel,
  });

  final String title;
  final String enterPasscode;
  final String setPasscode;
  final String confirmPasscode;
  final String currentPasscode;
  final String mismatchError;
  final String wrongPasscodeError;
  final String Function(int seconds) lockedOutMessage;
  final String cancelLabel;
}

/// Lifecycle-aware overlay gate that covers the entire app with a passcode
/// screen whenever [isLocked] is true, preserving underlying route state.
class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.listenable,
    required this.isLocked,
    required this.lockoutUntil,
    required this.onUnlock,
    required this.onBackgrounded,
    required this.onResumed,
    required this.strings,
    required this.child,
    this.isBiometricEnabled,
    this.onBiometricUnlock,
  });

  final Listenable listenable;
  final bool Function() isLocked;
  final DateTime? Function() lockoutUntil;
  final bool Function(String passcode) onUnlock;
  final VoidCallback onBackgrounded;
  final VoidCallback onResumed;
  final AppLockStrings strings;
  final Widget child;
  final bool Function()? isBiometricEnabled;
  final Future<bool> Function()? onBiometricUnlock;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        widget.onBackgrounded();
      case AppLifecycleState.resumed:
        widget.onResumed();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.listenable,
      builder: (context, _) {
        final locked = widget.isLocked();
        return Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !locked,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  reverseDuration: const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInOutCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.97, end: 1).animate(
                        animation,
                      ),
                      child: child,
                    ),
                  ),
                  child: locked
                      ? _AppLockOverlay(
                          key: const ValueKey('appLockOverlayActive'),
                          strings: widget.strings,
                          lockoutUntil: widget.lockoutUntil,
                          onUnlock: widget.onUnlock,
                          biometricEnabled:
                              widget.isBiometricEnabled?.call() ?? false,
                          onBiometricUnlock: widget.onBiometricUnlock,
                        )
                      : const SizedBox.shrink(
                          key: ValueKey('appLockUnlockedPlaceholder'),
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AppLockOverlay extends StatefulWidget {
  const _AppLockOverlay({
    super.key,
    required this.strings,
    required this.lockoutUntil,
    required this.onUnlock,
    this.biometricEnabled = false,
    this.onBiometricUnlock,
  });

  final AppLockStrings strings;
  final DateTime? Function() lockoutUntil;
  final bool Function(String passcode) onUnlock;
  final bool biometricEnabled;
  final Future<bool> Function()? onBiometricUnlock;

  @override
  State<_AppLockOverlay> createState() => _AppLockOverlayState();
}

class _AppLockOverlayState extends State<_AppLockOverlay> {
  String? _errorText;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    if (widget.biometricEnabled && widget.onBiometricUnlock != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onBiometricUnlock!();
      });
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _refreshCooldownError() {
    final until = widget.lockoutUntil();
    if (until == null) return;
    final remaining = until.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      _cooldownTimer?.cancel();
      if (mounted) setState(() => _errorText = null);
      return;
    }
    setState(() => _errorText = widget.strings.lockedOutMessage(remaining));
    _cooldownTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final secs =
          widget.lockoutUntil()?.difference(DateTime.now()).inSeconds ?? 0;
      if (secs <= 0) {
        _cooldownTimer?.cancel();
        _cooldownTimer = null;
        setState(() => _errorText = null);
      } else {
        setState(() => _errorText = widget.strings.lockedOutMessage(secs));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppPasscodeScreen(
      key: const ValueKey('appLockOverlayScreen'),
      title: widget.strings.title,
      prompt: widget.strings.enterPasscode,
      errorText: _errorText,
      onBiometricUnlock: widget.biometricEnabled
          ? widget.onBiometricUnlock
          : null,
      onCompleted: (pin) {
        final until = widget.lockoutUntil();
        if (until != null && DateTime.now().isBefore(until)) {
          _refreshCooldownError();
          return false;
        }
        final ok = widget.onUnlock(pin);
        if (!ok) {
          if (widget.lockoutUntil() != null) {
            _refreshCooldownError();
          } else {
            setState(() => _errorText = widget.strings.wrongPasscodeError);
          }
        } else {
          setState(() => _errorText = null);
        }
        return ok;
      },
    );
  }
}

/// Shows a full-screen modal flow to set a new 4-digit passcode (enter +
/// confirm), returning the confirmed passcode or `null` if cancelled.
Future<String?> showSetPasscodeFlow(
  BuildContext context, {
  required AppLockStrings strings,
}) {
  return Navigator.of(context, rootNavigator: true).push<String>(
    MaterialPageRoute<String>(
      fullscreenDialog: true,
      builder: (_) => _SetPasscodeFlow(strings: strings),
    ),
  );
}

/// Shows a full-screen modal flow to verify the current 4-digit passcode,
/// returning `true` if verified or `false`/`null` if cancelled.
Future<bool> showVerifyPasscodeFlow(
  BuildContext context, {
  required AppLockStrings strings,
  required bool Function(String passcode) onVerify,
}) async {
  final result = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => _VerifyPasscodeFlow(
        strings: strings,
        onVerify: onVerify,
      ),
    ),
  );
  return result ?? false;
}

class _SetPasscodeFlow extends StatefulWidget {
  const _SetPasscodeFlow({required this.strings});

  final AppLockStrings strings;

  @override
  State<_SetPasscodeFlow> createState() => _SetPasscodeFlowState();
}

class _SetPasscodeFlowState extends State<_SetPasscodeFlow> {
  String? _firstPin;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final isConfirming = _firstPin != null;
    return AppPasscodeScreen(
      title: widget.strings.title,
      prompt: isConfirming
          ? widget.strings.confirmPasscode
          : widget.strings.setPasscode,
      errorText: _error,
      cancelLabel: widget.strings.cancelLabel,
      onCancel: () => Navigator.of(context).pop(),
      onCompleted: (pin) {
        if (!isConfirming) {
          setState(() {
            _firstPin = pin;
            _error = null;
          });
          return true;
        }
        if (pin == _firstPin) {
          Navigator.of(context).pop(pin);
          return true;
        }
        setState(() {
          _firstPin = null;
          _error = widget.strings.mismatchError;
        });
        return false;
      },
    );
  }
}

class _VerifyPasscodeFlow extends StatefulWidget {
  const _VerifyPasscodeFlow({
    required this.strings,
    required this.onVerify,
  });

  final AppLockStrings strings;
  final bool Function(String passcode) onVerify;

  @override
  State<_VerifyPasscodeFlow> createState() => _VerifyPasscodeFlowState();
}

class _VerifyPasscodeFlowState extends State<_VerifyPasscodeFlow> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    return AppPasscodeScreen(
      title: widget.strings.title,
      prompt: widget.strings.currentPasscode,
      errorText: _error,
      cancelLabel: widget.strings.cancelLabel,
      onCancel: () => Navigator.of(context).pop(false),
      onCompleted: (pin) {
        if (widget.onVerify(pin)) {
          Navigator.of(context).pop(true);
          return true;
        }
        setState(() => _error = widget.strings.wrongPasscodeError);
        return false;
      },
    );
  }
}

/// Telegram/WhatsApp-style 4-digit passcode entry screen with animated dots
/// and a responsive numeric keypad.
class AppPasscodeScreen extends StatefulWidget {
  const AppPasscodeScreen({
    super.key,
    required this.title,
    required this.prompt,
    required this.onCompleted,
    this.errorText,
    this.cancelLabel,
    this.onCancel,
    this.onBiometricUnlock,
    this.pinLength = 4,
  });

  final String title;
  final String prompt;
  final bool Function(String passcode) onCompleted;
  final String? errorText;
  final String? cancelLabel;
  final VoidCallback? onCancel;
  final Future<bool> Function()? onBiometricUnlock;
  final int pinLength;

  @override
  State<AppPasscodeScreen> createState() => _AppPasscodeScreenState();
}

class _AppPasscodeScreenState extends State<AppPasscodeScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onDigit(int digit) {
    if (_pin.length >= widget.pinLength) return;
    HapticFeedback.lightImpact();
    setState(() => _pin = '$_pin$digit');
    if (_pin.length == widget.pinLength) {
      final entered = _pin;
      final accepted = widget.onCompleted(entered);
      if (!accepted) {
        HapticFeedback.heavyImpact();
        _shakeController.forward(from: 0);
      }
      setState(() => _pin = '');
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompactHeight = constraints.maxHeight < 520;
            final keySize = isCompactHeight ? 54.0 : 66.0;
            final rowSpacing = isCompactHeight ? AppSpacing.sm : AppSpacing.md;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: isCompactHeight ? 52 : 64,
                        height: isCompactHeight ? 52 : 64,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.45,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: FaIcon(
                            FontAwesomeIcons.lock,
                            size: isCompactHeight ? 20 : 26,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: isCompactHeight ? AppSpacing.md : AppSpacing.lg,
                      ),
                      Text(
                        widget.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        widget.prompt,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(
                        height: isCompactHeight
                            ? AppSpacing.lg
                            : AppSpacing.xxl,
                      ),
                      AnimatedBuilder(
                        animation: _shakeController,
                        builder: (context, child) {
                          final offset =
                              math.sin(_shakeController.value * math.pi * 4) *
                              10 *
                              (1 - _shakeController.value);
                          return Transform.translate(
                            offset: Offset(offset, 0),
                            child: child,
                          );
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < widget.pinLength; i++) ...[
                              if (i > 0) const SizedBox(width: AppSpacing.lg),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < _pin.length
                                      ? colorScheme.primary
                                      : colorScheme.surface.withValues(
                                          alpha: 0,
                                        ),
                                  border: Border.all(
                                    color: widget.errorText != null
                                        ? colorScheme.error
                                        : (i < _pin.length
                                              ? colorScheme.primary
                                              : colorScheme.outline),
                                    width: 2,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        height: 22,
                        child: widget.errorText != null
                            ? Text(
                                widget.errorText!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                      ),
                      SizedBox(
                        height: isCompactHeight ? AppSpacing.md : AppSpacing.xl,
                      ),
                      // Numeric keypad forced LTR so digits 1-2-3 always read
                      // left-to-right regardless of app locale.
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final row in const [
                              [1, 2, 3],
                              [4, 5, 6],
                              [7, 8, 9],
                            ]) ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  for (final d in row)
                                    _KeypadDigitButton(
                                      digit: d,
                                      size: keySize,
                                      onPressed: () => _onDigit(d),
                                    ),
                                ],
                              ),
                              SizedBox(height: rowSpacing),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                SizedBox(
                                  width: keySize,
                                  height: keySize,
                                  child: widget.onCancel != null
                                      ? TextButton(
                                          onPressed: widget.onCancel,
                                          child: Text(
                                            widget.cancelLabel ?? '',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        )
                                      : (widget.onBiometricUnlock != null
                                            ? IconButton(
                                                key: const ValueKey(
                                                  'appLockBiometricButton',
                                                ),
                                                onPressed:
                                                    widget.onBiometricUnlock,
                                                icon: FaIcon(
                                                  FontAwesomeIcons.fingerprint,
                                                  size: 24,
                                                  color: colorScheme.primary,
                                                ),
                                              )
                                            : null),
                                ),
                                _KeypadDigitButton(
                                  digit: 0,
                                  size: keySize,
                                  onPressed: () => _onDigit(0),
                                ),
                                SizedBox(
                                  width: keySize,
                                  height: keySize,
                                  child: IconButton(
                                    key: const ValueKey('appLockBackspace'),
                                    onPressed: _onBackspace,
                                    icon: const FaIcon(
                                      FontAwesomeIcons.deleteLeft,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _KeypadDigitButton extends StatelessWidget {
  const _KeypadDigitButton({
    required this.digit,
    required this.size,
    required this.onPressed,
  });

  final int digit;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('appLockDigit-$digit'),
          onTap: onPressed,
          child: Center(
            child: Text(
              '$digit',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
