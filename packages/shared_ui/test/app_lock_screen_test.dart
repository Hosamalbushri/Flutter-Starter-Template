import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

class _FakeLockController extends ChangeNotifier {
  _FakeLockController({bool locked = true}) : _locked = locked;

  bool _locked;
  bool get locked => _locked;

  bool unlock(String pin) {
    if (pin == '1234') {
      _locked = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  void lock() {
    _locked = true;
    notifyListeners();
  }
}

void main() {
  const strings = AppLockStrings(
    title: 'App Lock',
    enterPasscode: 'Enter your passcode',
    setPasscode: 'Set a 4-digit passcode',
    confirmPasscode: 'Confirm your passcode',
    currentPasscode: 'Enter current passcode',
    mismatchError: 'Passcodes do not match.',
    wrongPasscodeError: 'Incorrect passcode.',
    lockedOutMessage: _lockedOut,
    cancelLabel: 'Cancel',
  );

  testWidgets('AppLockGate blocks child until correct PIN is entered', (
    tester,
  ) async {
    final controller = _FakeLockController(locked: true);

    await tester.pumpWidget(
      MaterialApp(
        home: AppLockGate(
          listenable: controller,
          isLocked: () => controller.locked,
          lockoutUntil: () => null,
          onUnlock: controller.unlock,
          onBackgrounded: () {},
          onResumed: () {},
          strings: strings,
          child: const Scaffold(body: Center(child: Text('Unlocked Content'))),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('appLockOverlayScreen')),
      findsOneWidget,
    );

    // Wrong PIN shows error and keeps lock overlay.
    for (final d in [0, 0, 0, 0]) {
      await tester.tap(find.byKey(ValueKey('appLockDigit-$d')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Incorrect passcode.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('appLockOverlayScreen')),
      findsOneWidget,
    );

    // Correct PIN unlocks and reveals child.
    for (final d in [1, 2, 3, 4]) {
      await tester.tap(find.byKey(ValueKey('appLockDigit-$d')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('appLockOverlayScreen')), findsNothing);
    expect(find.text('Unlocked Content'), findsOneWidget);
  });
}

String _lockedOut(int seconds) => 'Locked out for ${seconds}s';
