import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';

class _InMemorySecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> data = {};

  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => Map.of(data);

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => data.remove(key);
}

void main() {
  late _InMemorySecureStorage storage;
  late DateTime currentTime;
  late SecureAppLockStore store;

  setUp(() {
    storage = _InMemorySecureStorage();
    currentTime = DateTime(2026, 11, 27, 12);
    store = SecureAppLockStore(storage, now: () => currentTime);
  });

  test('setPasscode enables lock with salted hash and verifies PIN', () async {
    await store.load();
    expect(store.isEnabled, isFalse);
    expect(store.isLocked, isFalse);

    await store.setPasscode('1234');
    expect(store.isEnabled, isTrue);
    expect(store.isLocked, isFalse);
    expect(store.verifyPasscode('1234'), isTrue);
    expect(store.verifyPasscode('0000'), isFalse);
    // Stored hash must not be plaintext PIN.
    expect(storage.data['app_lock.hash'], isNot('1234'));

    // Cold-start reload engages lock immediately.
    final reloaded = SecureAppLockStore(storage, now: () => currentTime);
    await reloaded.load();
    expect(reloaded.isEnabled, isTrue);
    expect(reloaded.isLocked, isTrue);
    expect(reloaded.unlock('1234'), isTrue);
    expect(reloaded.isLocked, isFalse);
  });

  test('throttles unlock for 30s after 5 failed attempts', () async {
    await store.setPasscode('2580');
    store.lock();
    expect(store.isLocked, isTrue);

    for (var i = 0; i < 5; i++) {
      expect(store.unlock('9999'), isFalse);
    }
    expect(store.failedAttempts, 5);
    expect(store.lockoutUntil, isNotNull);

    // Even the correct PIN is rejected during cooldown.
    expect(store.unlock('2580'), isFalse);
    expect(store.isLocked, isTrue);

    // After 30 seconds, correct PIN unlocks and resets attempts.
    currentTime = currentTime.add(const Duration(seconds: 31));
    expect(store.unlock('2580'), isTrue);
    expect(store.isLocked, isFalse);
    expect(store.failedAttempts, 0);
    expect(store.lockoutUntil, isNull);
  });

  test('auto-locks on resume only after timeoutDuration elapses', () async {
    await store.setPasscode('4321');
    await store.setTimeout(const Duration(minutes: 1));

    store.onAppBackgrounded();
    currentTime = currentTime.add(const Duration(seconds: 30));
    store.onAppResumed();
    expect(store.isLocked, isFalse);

    store.onAppBackgrounded();
    currentTime = currentTime.add(const Duration(minutes: 1));
    store.onAppResumed();
    expect(store.isLocked, isTrue);
  });

  test('disable clears persisted passcode and unlocks', () async {
    await store.setPasscode('1111');
    store.lock();
    await store.disable();

    expect(store.isEnabled, isFalse);
    expect(store.isLocked, isFalse);
    expect(storage.data.containsKey('app_lock.hash'), isFalse);
    expect(storage.data.containsKey('app_lock.salt'), isFalse);
  });

  test('persists failed attempts and lockout across reloads', () async {
    await store.setPasscode('2580');
    store.lock();

    for (var i = 0; i < 5; i++) {
      expect(store.unlock('9999'), isFalse);
    }
    await Future<void>.delayed(Duration.zero);

    final reloaded = SecureAppLockStore(storage, now: () => currentTime);
    await reloaded.load();

    expect(reloaded.failedAttempts, 5);
    expect(reloaded.lockoutUntil, isNotNull);
    expect(reloaded.unlock('2580'), isFalse);
  });
}
