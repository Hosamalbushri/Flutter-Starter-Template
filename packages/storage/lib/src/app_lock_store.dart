import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';
import 'package:local_auth/local_auth.dart';

/// Persists and enforces the device-level App Lock (passcode + biometrics +
/// auto-lock timeout) in platform-encrypted storage, modeled after
/// Telegram/WhatsApp.
abstract interface class AppLockStore implements Listenable {
  /// Whether App Lock is currently enabled.
  bool get isEnabled;

  /// Whether biometric unlock (fingerprint / Face ID) is enabled.
  bool get isBiometricEnabled;

  /// Whether the app UI is currently locked and requires passcode entry.
  bool get isLocked;

  /// How long the app may stay in the background before auto-locking.
  Duration get timeoutDuration;

  /// Number of consecutive failed unlock attempts since the last success.
  int get failedAttempts;

  /// Timestamp until which unlock attempts are throttled, or `null`.
  DateTime? get lockoutUntil;

  /// Loads persisted App Lock state and locks immediately if enabled.
  Future<void> load();

  /// Enables App Lock (or updates the passcode) with a salted SHA-256 hash.
  Future<void> setPasscode(String passcode);

  /// Verifies [passcode] against the stored hash without changing lock state.
  bool verifyPasscode(String passcode);

  /// Attempts to unlock with [passcode]. Returns `true` on success.
  bool unlock(String passcode);

  /// Locks the app immediately when App Lock is enabled.
  void lock();

  /// Disables App Lock and wipes the stored passcode hash/salt.
  Future<void> disable();

  /// Updates the auto-lock background timeout.
  Future<void> setTimeout(Duration timeout);

  /// Whether this device supports biometric authentication.
  Future<bool> canUseBiometrics();

  /// Enables or disables biometric unlock.
  Future<void> setBiometricEnabled({required bool enabled});

  /// Prompts the OS biometric sheet and unlocks on success.
  Future<bool> authenticateWithBiometrics({required String localizedReason});

  /// Records when the app moved to the background.
  void onAppBackgrounded();

  /// Evaluates whether the background duration exceeded [timeoutDuration]
  /// and locks if needed.
  void onAppResumed();
}

const _kEnabledKey = 'app_lock.enabled';
const _kBiometricKey = 'app_lock.biometric_enabled';
const _kSaltKey = 'app_lock.salt';
const _kHashKey = 'app_lock.hash';
const _kTimeoutKey = 'app_lock.timeout_seconds';
const _kFailedAttemptsKey = 'app_lock.failed_attempts';
const _kLockoutUntilKey = 'app_lock.lockout_until_ms';

@LazySingleton(as: AppLockStore)
class SecureAppLockStore extends ChangeNotifier implements AppLockStore {
  SecureAppLockStore(
    this._storage, {
    DateTime Function()? now,
    this._localAuth,
  }) : _now = now ?? DateTime.now;

  @factoryMethod
  factory SecureAppLockStore.fromDi(FlutterSecureStorage storage) =>
      SecureAppLockStore(storage);

  final FlutterSecureStorage _storage;
  final DateTime Function() _now;
  final LocalAuthentication? _localAuth;

  bool _isEnabled = false;
  bool _isBiometricEnabled = false;
  bool _isLocked = false;
  String? _salt;
  String? _hash;
  Duration _timeoutDuration = Duration.zero;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;
  DateTime? _backgroundedAt;
  bool _loaded = false;
  Future<void>? _loadFuture;

  @override
  bool get isEnabled => _isEnabled;

  @override
  bool get isBiometricEnabled => _isBiometricEnabled;

  @override
  bool get isLocked => _isLocked;

  @override
  Duration get timeoutDuration => _timeoutDuration;

  @override
  int get failedAttempts => _failedAttempts;

  @override
  DateTime? get lockoutUntil => _lockoutUntil;

  @override
  Future<void> load() => _loadFuture ??= _loadImpl();

  Future<void> _loadImpl() async {
    if (_loaded) return;
    final values = await _storage.readAll();
    _salt = values[_kSaltKey];
    _hash = values[_kHashKey];
    _isEnabled =
        values[_kEnabledKey] == 'true' && _salt != null && _hash != null;
    _isBiometricEnabled = _isEnabled && values[_kBiometricKey] == 'true';
    final timeoutSeconds = int.tryParse(values[_kTimeoutKey] ?? '');
    if (timeoutSeconds != null && timeoutSeconds >= 0) {
      _timeoutDuration = Duration(seconds: timeoutSeconds);
    }
    final failedAttempts = int.tryParse(values[_kFailedAttemptsKey] ?? '');
    if (failedAttempts != null && failedAttempts > 0) {
      _failedAttempts = failedAttempts;
    }
    final lockoutUntilMs = int.tryParse(values[_kLockoutUntilKey] ?? '');
    if (lockoutUntilMs != null) {
      final restoredLockout = DateTime.fromMillisecondsSinceEpoch(
        lockoutUntilMs,
      );
      if (_now().isBefore(restoredLockout)) {
        _lockoutUntil = restoredLockout;
      } else {
        unawaited(_storage.delete(key: _kLockoutUntilKey));
      }
    }
    _isLocked = _isEnabled;
    _loaded = true;
    notifyListeners();
  }

  @override
  Future<void> setPasscode(String passcode) async {
    await _loadFuture;
    final salt = _generateSalt();
    final hash = _hashPasscode(salt, passcode);
    _salt = salt;
    _hash = hash;
    _isEnabled = true;
    _isLocked = false;
    _failedAttempts = 0;
    _lockoutUntil = null;
    _loaded = true;
    await Future.wait([
      _storage.write(key: _kEnabledKey, value: 'true'),
      _storage.write(key: _kSaltKey, value: salt),
      _storage.write(key: _kHashKey, value: hash),
      _storage.delete(key: _kFailedAttemptsKey),
      _storage.delete(key: _kLockoutUntilKey),
    ]);
    notifyListeners();
  }

  @override
  bool verifyPasscode(String passcode) {
    final salt = _salt;
    final hash = _hash;
    if (!_isEnabled || salt == null || hash == null) return false;
    return _constantTimeEquals(_hashPasscode(salt, passcode), hash);
  }

  @override
  bool unlock(String passcode) {
    if (!_isEnabled || !_isLocked) return true;
    final lockout = _lockoutUntil;
    if (lockout != null && _now().isBefore(lockout)) {
      return false;
    }
    if (verifyPasscode(passcode)) {
      _isLocked = false;
      _failedAttempts = 0;
      _lockoutUntil = null;
      _backgroundedAt = null;
      _persistLockoutState();
      notifyListeners();
      return true;
    }
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _lockoutUntil = _now().add(const Duration(seconds: 30));
    }
    _persistLockoutState();
    notifyListeners();
    return false;
  }

  void _persistLockoutState() {
    if (_failedAttempts <= 0) {
      unawaited(_storage.delete(key: _kFailedAttemptsKey));
    } else {
      unawaited(
        _storage.write(
          key: _kFailedAttemptsKey,
          value: _failedAttempts.toString(),
        ),
      );
    }
    final lockout = _lockoutUntil;
    if (lockout == null) {
      unawaited(_storage.delete(key: _kLockoutUntilKey));
    } else {
      unawaited(
        _storage.write(
          key: _kLockoutUntilKey,
          value: lockout.millisecondsSinceEpoch.toString(),
        ),
      );
    }
  }

  @override
  void lock() {
    if (!_isEnabled || _isLocked) return;
    _isLocked = true;
    notifyListeners();
  }

  @override
  Future<void> disable() async {
    await _loadFuture;
    _isEnabled = false;
    _isBiometricEnabled = false;
    _isLocked = false;
    _salt = null;
    _hash = null;
    _failedAttempts = 0;
    _lockoutUntil = null;
    _backgroundedAt = null;
    await Future.wait([
      _storage.delete(key: _kEnabledKey),
      _storage.delete(key: _kBiometricKey),
      _storage.delete(key: _kSaltKey),
      _storage.delete(key: _kHashKey),
      _storage.delete(key: _kFailedAttemptsKey),
      _storage.delete(key: _kLockoutUntilKey),
    ]);
    notifyListeners();
  }

  @override
  Future<void> setTimeout(Duration timeout) async {
    await _loadFuture;
    _timeoutDuration = timeout;
    await _storage.write(
      key: _kTimeoutKey,
      value: timeout.inSeconds.toString(),
    );
    notifyListeners();
  }

  @override
  Future<bool> canUseBiometrics() async {
    try {
      final auth = _localAuth ?? LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      final canCheck = await auth.canCheckBiometrics;
      final available = await auth.getAvailableBiometrics();
      return supported || canCheck || available.isNotEmpty;
    } on Object catch (error) {
      debugPrint('AppLockStore.canUseBiometrics failed: $error');
      return false;
    }
  }

  @override
  Future<void> setBiometricEnabled({required bool enabled}) async {
    await _loadFuture;
    _isBiometricEnabled = enabled;
    await _storage.write(
      key: _kBiometricKey,
      value: enabled ? 'true' : 'false',
    );
    notifyListeners();
  }

  @override
  Future<bool> authenticateWithBiometrics({
    required String localizedReason,
  }) async {
    if (!_isEnabled || !_isBiometricEnabled) return false;
    try {
      final auth = _localAuth ?? LocalAuthentication();
      final authenticated = await auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (authenticated) {
        _isLocked = false;
        _failedAttempts = 0;
        _lockoutUntil = null;
        _backgroundedAt = null;
        notifyListeners();
      }
      return authenticated;
    } on Object {
      return false;
    }
  }

  @override
  void onAppBackgrounded() {
    if (!_isEnabled || _isLocked) return;
    _backgroundedAt ??= _now();
  }

  @override
  void onAppResumed() {
    if (!_isEnabled || _isLocked) {
      _backgroundedAt = null;
      return;
    }
    final bg = _backgroundedAt;
    _backgroundedAt = null;
    if (bg == null) return;
    if (_now().difference(bg) >= _timeoutDuration) {
      _isLocked = true;
      notifyListeners();
    }
  }

  static String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return [
      for (final b in bytes) b.toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  static String _hashPasscode(String salt, String passcode) {
    final bytes = utf8.encode('$salt:$passcode');
    return sha256.convert(bytes).toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
