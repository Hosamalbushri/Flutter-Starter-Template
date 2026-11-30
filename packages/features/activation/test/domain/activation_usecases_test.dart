import 'package:architecture/architecture.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:feature_activation/src/data/datasources/activation_local_data_source.dart';
import 'package:feature_activation/src/data/datasources/device_fingerprint_service.dart';
import 'package:feature_activation/src/data/datasources/offline_license_verifier.dart';
import 'package:feature_activation/src/data/repositories/activation_repository_impl.dart';
import 'package:feature_activation/src/domain/entities/activation.dart';
import 'package:feature_activation/src/domain/repositories/activation_repository.dart';
import 'package:feature_activation/src/domain/usecases/get_entitlements.dart';
import 'package:feature_activation/src/domain/usecases/redeem_license_key.dart';
import 'package:feature_activation/src/presentation/bloc/activation_cubit.dart';
import 'package:feature_activation/src/presentation/bloc/activation_state.dart';
import 'package:feature_activation/src/presentation/live_entitlements_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';
import 'package:test_utils/test_utils.dart';

class _MockActivationRepository extends Mock implements ActivationRepository {}

class _MockEntitlementsReader extends Mock implements EntitlementsReader {}

class _FakeSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> store = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => store[key];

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
      store.remove(key);
    } else {
      store[key] = value;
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
    store.remove(key);
  }
}

class _FakeDeviceFingerprintService extends Fake
    implements DeviceFingerprintService {
  @override
  Future<String> getRawDeviceId() async => '8F3A91C24B70E1D5';
}

class _FakeAuthTokenStore extends Fake implements AuthTokenStore {
  @override
  String? activeAccountId = 'u1';
}

void main() {
  late _MockActivationRepository repo;
  late _MockEntitlementsReader reader;

  setUp(() {
    repo = _MockActivationRepository();
    reader = _MockEntitlementsReader();
  });

  group('QuotaStatus', () {
    test('enforces finite limits and allows unlimited (-1)', () {
      const finite = QuotaStatus(limit: 20, used: 20);
      expect(finite.isExceeded, isTrue);
      expect(finite.canConsume(), isFalse);
      expect(finite.remaining, 0);

      const unlimited = QuotaStatus(limit: QuotaStatus.unlimited, used: 500);
      expect(unlimited.isUnlimited, isTrue);
      expect(unlimited.isExceeded, isFalse);
      expect(unlimited.canConsume(100), isTrue);
    });
  });

  group('RedeemLicenseKeyUseCase', () {
    test(
      'rejects short/empty keys locally without calling repository',
      () async {
        final useCase = RedeemLicenseKeyUseCase(repo);
        final result = await useCase(
          const RedeemLicenseParams(userId: 'u1', licenseKey: '  ab '),
        );
        expect(result, isA<Err<EntitlementsSnapshot>>());
        expect(
          (result as Err<EntitlementsSnapshot>).failure,
          isA<InvalidLicenseKeyFailure>(),
        );
        verifyNever(
          () => repo.redeemLicenseKey(
            userId: any(named: 'userId'),
            licenseKey: any(named: 'licenseKey'),
          ),
        );
      },
    );

    test('normalizes key to uppercase and delegates to repository', () async {
      const proSnapshot = EntitlementsSnapshot(
        plan: SubscriptionPlan.pro,
        features: {PaidFeature.unlimitedBookmarks},
        quotas: {
          QuotaKey.bookmarks: QuotaStatus(limit: -1, used: 3),
        },
      );
      when(
        () => repo.redeemLicenseKey(userId: 'u1', licenseKey: 'PRO-2026-DEMO'),
      ).thenAnswer((_) async => const Ok(proSnapshot));

      final useCase = RedeemLicenseKeyUseCase(repo);
      final result = await useCase(
        const RedeemLicenseParams(userId: 'u1', licenseKey: ' pro-2026-demo '),
      );
      expect(result, isA<Ok<EntitlementsSnapshot>>());
      expect((result as Ok<EntitlementsSnapshot>).value, proSnapshot);
    });
  });

  group('ActivationCubit', () {
    const proSnapshot = EntitlementsSnapshot(
      plan: SubscriptionPlan.pro,
      features: {PaidFeature.unlimitedBookmarks},
      quotas: {
        QuotaKey.bookmarks: QuotaStatus(limit: -1, used: 1),
      },
    );

    blocTest<ActivationCubit, ActivationState>(
      'emits loading then updated snapshot on load()',
      build: () {
        when(() => repo.getEntitlements(userId: 'u1')).thenAnswer(
          (_) async => const Ok(proSnapshot),
        );
        return ActivationCubit(
          GetEntitlementsUseCase(repo),
          RedeemLicenseKeyUseCase(repo),
          reader,
        );
      },
      act: (cubit) => cubit.load('u1'),
      expect: () => [
        ActivationState(isLoading: true),
        ActivationState(snapshot: proSnapshot, isLoading: false),
      ],
    );
  });

  group('OfflineLicenseVerifier', () {
    const testPrivateKeyB64 = 'ifpFSFfTna27XrTl9lSdJ8dATnuqfLKlf6HEpPNFjgw';
    final verifier = OfflineLicenseVerifier();

    test('verifies valid signed offline FST1 key', () async {
      final key = OfflineLicenseVerifier.generateKey(
        plan: SubscriptionPlan.pro,
        expiresAt: DateTime.utc(2099, 12, 31),
      );
      final dto = await verifier.verify(key, now: DateTime.utc(2026, 1, 1));
      expect(dto, isNotNull);
      expect(dto!.plan, 'pro');
      expect(dto.features, contains('unlimited_bookmarks'));
    });

    test('rejects tampered or expired offline FST1 key', () async {
      final key = OfflineLicenseVerifier.generateKey(
        plan: SubscriptionPlan.pro,
        expiresAt: DateTime.utc(2025, 1, 1),
      );
      expect(
        await verifier.verify(key, now: DateTime.utc(2026, 1, 1)),
        isNull,
      );
      expect(await verifier.verify('${key}tampered'), isNull);
    });

    test('verifies Ed25519 FST2 key only on the matching device', () async {
      final testVerifier = OfflineLicenseVerifier.withPublicKey(
        'Bfyk6UKHAhZVtTGijUR0wtwFzXpEtjS7vyFh_QdhmY4',
      );
      const deviceCode = 'DEV-8F3A-91C2-4B70-E1D5';
      final key = await OfflineLicenseVerifier.generateKeyV2(
        plan: SubscriptionPlan.enterprise,
        privateKeyBase64: testPrivateKeyB64,
        deviceId: deviceCode,
        expiresAt: DateTime.utc(2099, 12, 31),
      );

      // Same device (formatted or raw) succeeds.
      final validDto = await testVerifier.verify(
        key,
        currentDeviceId: '8F3A91C24B70E1D5',
        now: DateTime.utc(2026, 1, 1),
      );
      expect(validDto, isNotNull);
      expect(validDto!.plan, 'enterprise');
      expect(validDto.features, contains('multi_account'));

      // Different device is rejected.
      expect(
        await testVerifier.verify(
          key,
          currentDeviceId: '1111222233334444',
          now: DateTime.utc(2026, 1, 1),
        ),
        isNull,
      );

      // Missing device ID is rejected.
      expect(
        await testVerifier.verify(key, now: DateTime.utc(2026, 1, 1)),
        isNull,
      );
    });

    test('DeviceFingerprintService normalizes and formats device codes', () {
      expect(
        DeviceFingerprintService.normalizeDeviceId('dev-8f3a-91c2-4b70-e1d5'),
        '8F3A91C24B70E1D5',
      );
      expect(
        DeviceFingerprintService.formatDeviceCode('8F3A91C24B70E1D5'),
        'DEV-8F3A-91C2-4B70-E1D5',
      );
    });

    test(
      'locks an offline FST2 key to the first account on the device',
      () async {
        final storage = _FakeSecureStorage();
        final local = ActivationLocalDataSource(storage);
        final testVerifier = OfflineLicenseVerifier.withPublicKey(
          'Bfyk6UKHAhZVtTGijUR0wtwFzXpEtjS7vyFh_QdhmY4',
        );
        final repository = ActivationRepositoryImpl(
          local,
          testVerifier,
          _FakeDeviceFingerprintService(),
        );

        final key = await OfflineLicenseVerifier.generateKeyV2(
          plan: SubscriptionPlan.pro,
          privateKeyBase64: testPrivateKeyB64,
          deviceId: 'DEV-8F3A-91C2-4B70-E1D5',
          expiresAt: DateTime.utc(2099, 12, 31),
        );

        // First account claims the key successfully.
        final first = await repository.redeemLicenseKey(
          userId: 'u1',
          licenseKey: key,
        );
        expect(first, isA<Ok<EntitlementsSnapshot>>());

        // Same account can re-redeem its own key.
        final sameAccount = await repository.redeemLicenseKey(
          userId: 'u1',
          licenseKey: key,
        );
        expect(sameAccount, isA<Ok<EntitlementsSnapshot>>());

        // Second account on the same device is rejected.
        final secondAccount = await repository.redeemLicenseKey(
          userId: 'u2',
          licenseKey: key,
        );
        expect(secondAccount, isA<Err<EntitlementsSnapshot>>());
        expect(
          (secondAccount as Err<EntitlementsSnapshot>).failure,
          isA<InvalidLicenseKeyFailure>(),
        );
      },
    );
  });

  group('LiveEntitlementsReader', () {
    test(
      'preserves local usage on same-account update and clears on switch',
      () {
        final tokenStore = _FakeAuthTokenStore();
        final liveReader = LiveEntitlementsReader(
          GetEntitlementsUseCase(repo),
          repo,
          tokenStore,
        );

        liveReader.updateSnapshot(
          EntitlementsSnapshot.freeDefaults(),
          userId: 'u1',
        );
        liveReader.syncLocalUsage(QuotaKey.bookmarks, 12);
        expect(liveReader.quotaFor(QuotaKey.bookmarks).used, 12);

        // Upgrading or refreshing the same account keeps local usage intact.
        liveReader.updateSnapshot(
          const EntitlementsSnapshot(
            plan: SubscriptionPlan.pro,
            features: {PaidFeature.unlimitedBookmarks},
            quotas: {QuotaKey.bookmarks: QuotaStatus(limit: -1, used: 0)},
          ),
          userId: 'u1',
        );
        expect(liveReader.quotaFor(QuotaKey.bookmarks).used, 12);

        // Switching to a different account clears previous account's overrides.
        liveReader.updateSnapshot(
          EntitlementsSnapshot.freeDefaults(),
          userId: 'u2',
        );
        expect(liveReader.quotaFor(QuotaKey.bookmarks).used, 0);
      },
    );
  });
}
