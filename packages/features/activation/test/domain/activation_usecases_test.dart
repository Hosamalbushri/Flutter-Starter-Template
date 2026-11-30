import 'package:architecture/architecture.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:feature_activation/src/data/datasources/offline_license_verifier.dart';
import 'package:feature_activation/src/domain/entities/activation.dart';
import 'package:feature_activation/src/domain/repositories/activation_repository.dart';
import 'package:feature_activation/src/domain/usecases/get_entitlements.dart';
import 'package:feature_activation/src/domain/usecases/redeem_license_key.dart';
import 'package:feature_activation/src/presentation/bloc/activation_cubit.dart';
import 'package:feature_activation/src/presentation/bloc/activation_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:test_utils/test_utils.dart';

class _MockActivationRepository extends Mock implements ActivationRepository {}

class _MockEntitlementsReader extends Mock implements EntitlementsReader {}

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
          (_) async => Ok(proSnapshot),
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
    final verifier = OfflineLicenseVerifier();

    test('verifies valid signed offline FST1 key', () {
      final key = OfflineLicenseVerifier.generateKey(
        plan: SubscriptionPlan.pro,
        expiresAt: DateTime.utc(2099, 12, 31),
      );
      final dto = verifier.verify(key, now: DateTime.utc(2026, 1, 1));
      expect(dto, isNotNull);
      expect(dto!.plan, 'pro');
      expect(dto.features, contains('unlimited_bookmarks'));
    });

    test('rejects tampered or expired offline FST1 key', () {
      final key = OfflineLicenseVerifier.generateKey(
        plan: SubscriptionPlan.pro,
        expiresAt: DateTime.utc(2025, 1, 1),
      );
      expect(
        verifier.verify(key, now: DateTime.utc(2026, 1, 1)),
        isNull,
      );
      expect(verifier.verify('${key}tampered'), isNull);
    });
  });
}
