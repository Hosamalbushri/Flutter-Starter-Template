import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';

class _FakeSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> data = {};
  Completer<void>? readGate;
  Exception? readError;
  Exception? writeError;
  int readCount = 0;
  int writeCount = 0;

  void holdReads() => readGate = Completer<void>();

  void releaseReads() {
    readGate?.complete();
    readGate = null;
  }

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
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    readCount++;
    if (readGate != null) {
      await readGate!.future;
    }
    if (readError != null) throw readError!;
    return data[key];
  }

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
    writeCount++;
    if (writeError != null) throw writeError!;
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
  }) async {
    data.remove(key);
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    data.clear();
  }
}

void main() {
  const storageKey = 'push.installation_id';
  final uuidV4Pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  late _FakeSecureStorage storage;
  late SecureInstallationIdStore store;

  setUp(() {
    storage = _FakeSecureStorage();
    store = SecureInstallationIdStore(storage);
  });

  group('SecureInstallationIdStore', () {
    test('first access generates and persists a valid UUID v4', () async {
      final id = await store.getOrCreate();

      expect(id, matches(uuidV4Pattern));
      expect(store.cachedId, id);
      expect(storage.data[storageKey], id);
      expect(storage.writeCount, 1);
    });

    test(
      'repeated access returns the same ID without extra storage writes',
      () async {
        final first = await store.getOrCreate();
        final second = await store.getOrCreate();
        final freshStore = SecureInstallationIdStore(storage);
        final fromNewInstance = await freshStore.getOrCreate();

        expect(second, first);
        expect(fromNewInstance, first);
        expect(storage.writeCount, 1);
      },
    );

    test(
      'concurrent access shares one initialization and returns one ID',
      () async {
        storage.holdReads();

        final futures = [
          store.getOrCreate(),
          store.getOrCreate(),
          store.getOrCreate(),
          store.getOrCreate(),
        ];

        // Let all calls reach the gated read.
        await Future<void>.delayed(Duration.zero);
        storage.releaseReads();

        final results = await Future.wait(futures);

        expect(results.toSet(), hasLength(1));
        expect(results.first, matches(uuidV4Pattern));
        expect(storage.readCount, 1);
        expect(storage.writeCount, 1);
      },
    );

    test('replaces empty or invalid persisted values safely', () async {
      for (final invalid in [
        '',
        '   ',
        'not-a-uuid',
        '12345678-1234-1234-8234-123456789abc', // v1, not v4
      ]) {
        final localStorage = _FakeSecureStorage()..data[storageKey] = invalid;
        final localStore = SecureInstallationIdStore(localStorage);

        final id = await localStore.getOrCreate();

        expect(id, matches(uuidV4Pattern));
        expect(localStorage.data[storageKey], id);
        expect(localStorage.writeCount, 1);
      }
    });

    test('propagates storage errors and allows subsequent recovery', () async {
      storage.readError = const FormatException('keychain locked');

      await expectLater(store.getOrCreate(), throwsFormatException);
      expect(store.cachedId, isNull);

      storage.readError = null;
      storage.writeError = const FormatException('write failed');
      await expectLater(store.getOrCreate(), throwsFormatException);
      expect(store.cachedId, isNull);

      storage.writeError = null;
      final recovered = await store.getOrCreate();
      expect(recovered, matches(uuidV4Pattern));
    });

    test('account changes do not affect the installation ID', () async {
      final tokenStore = SecureAuthTokenStore(storage);
      await tokenStore.load();

      final idBefore = await store.getOrCreate();

      await tokenStore.saveAccountTokens(
        accountId: 'user-a',
        accessToken: 'acc-a',
        refreshToken: 'ref-a',
      );
      await tokenStore.setActiveAccount('user-a');
      expect(await store.getOrCreate(), idBefore);

      await tokenStore.saveAccountTokens(
        accountId: 'user-b',
        accessToken: 'acc-b',
        refreshToken: 'ref-b',
      );
      await tokenStore.setActiveAccount('user-b');
      expect(await store.getOrCreate(), idBefore);

      await tokenStore.clearAccountTokens('user-a');
      await tokenStore.setActiveAccount(null);
      expect(await store.getOrCreate(), idBefore);
    });
  });
}
