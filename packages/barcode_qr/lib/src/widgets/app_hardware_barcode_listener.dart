import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_barcode_scanner_screen.dart';

/// Listens globally to HID keyboard-wedge barcode scanners (USB / Bluetooth)
/// using [HardwareKeyboard] physical keys so non-Latin IME layouts do not
/// corrupt scanned ASCII codes.
///
/// Automatically pauses when an [EditableText] has primary focus so normal
/// search/form typing is never intercepted.
class AppHardwareBarcodeListener extends StatefulWidget {
  const AppHardwareBarcodeListener({
    super.key,
    required this.onBarcodeScanned,
    required this.child,
    this.enabled,
    this.minLength = 3,
    this.interKeyTimeout = const Duration(milliseconds: 90),
    this.duplicateCooldown = const Duration(milliseconds: 80),
    this.captureWhenTextFocused = false,
  });

  final ValueChanged<String> onBarcodeScanned;
  final Widget child;
  final bool? enabled;
  final int minLength;
  final Duration interKeyTimeout;
  final Duration duplicateCooldown;
  final bool captureWhenTextFocused;

  @override
  State<AppHardwareBarcodeListener> createState() =>
      _AppHardwareBarcodeListenerState();
}

class _AppHardwareBarcodeListenerState
    extends State<AppHardwareBarcodeListener> {
  final StringBuffer _buffer = StringBuffer();
  DateTime? _lastKeyAt;
  String? _lastEmittedCode;
  DateTime? _lastEmittedAt;
  bool _shiftDown = false;

  bool get _isEnabled =>
      widget.enabled ??
      BarcodeScannerHelper.currentSettings.enableHardwareScanner;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _isTextFieldFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    return focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!mounted || !_isEnabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    if (event.physicalKey == PhysicalKeyboardKey.shiftLeft ||
        event.physicalKey == PhysicalKeyboardKey.shiftRight) {
      _shiftDown = event is KeyDownEvent || event is KeyRepeatEvent;
      return false;
    }

    if (event is! KeyDownEvent) return false;

    if (!widget.captureWhenTextFocused && _isTextFieldFocused()) {
      _buffer.clear();
      return false;
    }

    final now = DateTime.now();
    if (_lastKeyAt != null &&
        now.difference(_lastKeyAt!) > widget.interKeyTimeout) {
      _buffer.clear();
    }
    _lastKeyAt = now;

    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _buffer.toString().trim();
      _buffer.clear();
      if (code.length >= widget.minLength) {
        if (widget.duplicateCooldown > Duration.zero &&
            _lastEmittedCode == code &&
            _lastEmittedAt != null &&
            now.difference(_lastEmittedAt!) < widget.duplicateCooldown) {
          return true;
        }
        _lastEmittedCode = code;
        _lastEmittedAt = now;
        widget.onBarcodeScanned(code);
        return true;
      }
      return false;
    }

    final mapped = _physicalKeyToAscii(
      event.physicalKey,
      shift: _shiftDown || HardwareKeyboard.instance.isShiftPressed,
      fallbackCharacter: event.character,
    );
    if (mapped != null) {
      _buffer.write(mapped);
    }
    return false;
  }

  static String? _physicalKeyToAscii(
    PhysicalKeyboardKey key, {
    required bool shift,
    String? fallbackCharacter,
  }) {
    final digit = switch (key) {
      PhysicalKeyboardKey.digit0 || PhysicalKeyboardKey.numpad0 => '0',
      PhysicalKeyboardKey.digit1 || PhysicalKeyboardKey.numpad1 => '1',
      PhysicalKeyboardKey.digit2 || PhysicalKeyboardKey.numpad2 => '2',
      PhysicalKeyboardKey.digit3 || PhysicalKeyboardKey.numpad3 => '3',
      PhysicalKeyboardKey.digit4 || PhysicalKeyboardKey.numpad4 => '4',
      PhysicalKeyboardKey.digit5 || PhysicalKeyboardKey.numpad5 => '5',
      PhysicalKeyboardKey.digit6 || PhysicalKeyboardKey.numpad6 => '6',
      PhysicalKeyboardKey.digit7 || PhysicalKeyboardKey.numpad7 => '7',
      PhysicalKeyboardKey.digit8 || PhysicalKeyboardKey.numpad8 => '8',
      PhysicalKeyboardKey.digit9 || PhysicalKeyboardKey.numpad9 => '9',
      PhysicalKeyboardKey.minus ||
      PhysicalKeyboardKey.numpadSubtract => shift ? '_' : '-',
      PhysicalKeyboardKey.period || PhysicalKeyboardKey.numpadDecimal => '.',
      PhysicalKeyboardKey.slash || PhysicalKeyboardKey.numpadDivide => '/',
      PhysicalKeyboardKey.equal => shift ? '+' : '=',
      _ => null,
    };
    if (digit != null) return digit;

    final letter = _letterMap[key];
    if (letter != null) {
      return shift ? letter.toUpperCase() : letter;
    }

    if (fallbackCharacter != null &&
        fallbackCharacter.length == 1 &&
        fallbackCharacter.codeUnitAt(0) >= 0x20 &&
        fallbackCharacter.codeUnitAt(0) <= 0x7E) {
      return fallbackCharacter;
    }
    return null;
  }

  static final Map<PhysicalKeyboardKey, String> _letterMap = {
    PhysicalKeyboardKey.keyA: 'a',
    PhysicalKeyboardKey.keyB: 'b',
    PhysicalKeyboardKey.keyC: 'c',
    PhysicalKeyboardKey.keyD: 'd',
    PhysicalKeyboardKey.keyE: 'e',
    PhysicalKeyboardKey.keyF: 'f',
    PhysicalKeyboardKey.keyG: 'g',
    PhysicalKeyboardKey.keyH: 'h',
    PhysicalKeyboardKey.keyI: 'i',
    PhysicalKeyboardKey.keyJ: 'j',
    PhysicalKeyboardKey.keyK: 'k',
    PhysicalKeyboardKey.keyL: 'l',
    PhysicalKeyboardKey.keyM: 'm',
    PhysicalKeyboardKey.keyN: 'n',
    PhysicalKeyboardKey.keyO: 'o',
    PhysicalKeyboardKey.keyP: 'p',
    PhysicalKeyboardKey.keyQ: 'q',
    PhysicalKeyboardKey.keyR: 'r',
    PhysicalKeyboardKey.keyS: 's',
    PhysicalKeyboardKey.keyT: 't',
    PhysicalKeyboardKey.keyU: 'u',
    PhysicalKeyboardKey.keyV: 'v',
    PhysicalKeyboardKey.keyW: 'w',
    PhysicalKeyboardKey.keyX: 'x',
    PhysicalKeyboardKey.keyY: 'y',
    PhysicalKeyboardKey.keyZ: 'z',
  };

  @override
  Widget build(BuildContext context) => widget.child;
}
