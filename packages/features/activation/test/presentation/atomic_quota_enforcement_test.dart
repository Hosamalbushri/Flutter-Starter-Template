import 'package:architecture/architecture.dart';
import 'package:feature_activation/src/data/datasources/sealed_usage_store.dart';
import 'package:feature_activation/src/domain/entities/activation.dart';
import 'package:feature_activation/src/domain/repositories/activation_repository.dart';
import 'package:feature_activation/src/domain/usecases/get_entitlements.dart';
import 'package:feature_activation/src/presentation/live_entitlements_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';
import 'package:test_utils/test_utils.dart';

class _MockGetEntitlementsUseCase extends Mock
    implements GetEntitlementsUseCase {}

class _MockActivationRepository extends Mock implements ActivationRepository {}

class _MockAuthTokenStore extends Mock implements AuthTokenStore {}

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockGetEntitlementsUseCase getEntitlements;
  late _MockActivationRepository repository;
  late _MockAuthTokenStore tokenStore;
  late _MockSecureStorage secureStorage;
  late Map<String, String> backingMap;
  late SealedUsageStore usageStore;

  setUp(() {
    getEntitlements = _MockGetEntitlementsUseCase();
    repository = _MockActivationRepository();
    tokenStore = _MockAuthTokenStore();
    secureStorage = _MockSecureStorage();
    backingMap = <String, String>{};

    when(() => tokenStore.activeAccountId).thenReturn('user_1');
    when(
      () => secureStorage.read(key: any(named: 'key')),
    ).thenAnswer((inv) async => backingMap[inv.namedArguments[#key] as String]);
    when(
      () => secureStorage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((inv) async {
      final key = inv.namedArguments[#key] as String;
      final value = inv.namedArguments[#value] as String?;
      if (value != null) {
        backingMap[key] = value;
      }
    });
    when(
      () => secureStorage.delete(key: any(named: 'key')),
    ).thenAnswer((inv) async {
      backingMap.remove(inv.namedArguments[#key] as String);
    });

    usageStore = SealedUsageStore(secureStorage);
  });

  test(
    'concurrent runWithQuota calls serialize and never exceed the quota limit',
    () async {
      final reader = LiveEntitlementsReader(
        getEntitlements,
        repository,
        tokenStore,
        usageStore,
      );
      reader.updateSnapshot(
        const EntitlementsSnapshot(
          plan: SubscriptionPlan.free,
          features: {},
          quotas: {QuotaKey.documents: QuotaStatus(limit: 2, used: 0)},
        ),
        userId: 'user_1',
      );

      final results = await Future.wait(
        List.generate(
          5,
          (i) => reader.runWithQuota<int>(
            key: QuotaKey.documents,
            action: () async {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              return Ok(i);
            },
          ),
        ),
      );

      final successes = results.whereType<Ok<int>>().length;
      final failures = results.whereType<Err<int>>().length;

      expect(successes, 2);
      expect(failures, 3);
      expect(reader.quotaFor(QuotaKey.documents).used, 2);
    },
  );

  test(
    'rolls back reservation when action returns Err or throws',
    () async {
      final reader = LiveEntitlementsReader(
        getEntitlements,
        repository,
        tokenStore,
        usageStore,
      );
      reader.updateSnapshot(
        const EntitlementsSnapshot(
          plan: SubscriptionPlan.free,
          features: {},
          quotas: {QuotaKey.documents: QuotaStatus(limit: 2, used: 0)},
        ),
        userId: 'user_1',
      );

      final errResult = await reader.runWithQuota<void>(
        key: QuotaKey.documents,
        action: () async => const Err<void>(UnknownFailure()),
      );
      expect(errResult, isA<Err<void>>());
      expect(reader.quotaFor(QuotaKey.documents).used, 0);

      await expectLater(
        () => reader.runWithQuota<void>(
          key: QuotaKey.documents,
          action: () async => throw StateError('boom'),
        ),
        throwsStateError,
      );
      expect(reader.quotaFor(QuotaKey.documents).used, 0);
    },
  );

  test(
    'persists cumulative usage across restarts and rejects tampered storage',
    () async {
      when(() => getEntitlements('user_1')).thenAnswer(
        (_) async => const Ok(
          EntitlementsSnapshot(
            plan: SubscriptionPlan.free,
            features: {},
            quotas: {QuotaKey.documents: QuotaStatus(limit: 5, used: 0)},
          ),
        ),
      );

      final reader1 = LiveEntitlementsReader(
        getEntitlements,
        repository,
        tokenStore,
        usageStore,
      );
      await reader1.refresh();
      await reader1.runWithQuota<int>(
        key: QuotaKey.documents,
        amount: 2,
        action: () async => const Ok(1),
      );
      // Cumulative quota cannot be decremented manually.
      reader1.adjustLocalUsage(QuotaKey.documents, -1);
      expect(reader1.quotaFor(QuotaKey.documents).used, 2);

      // Simulate app restart with a fresh LiveEntitlementsReader instance.
      final reader2 = LiveEntitlementsReader(
        getEntitlements,
        repository,
        tokenStore,
        usageStore,
      );
      await reader2.refresh();
      expect(reader2.quotaFor(QuotaKey.documents).used, 2);

      // Tamper with sealed envelope in secure storage.
      final raw = backingMap['activation.usage.user_1']!;
      backingMap['activation.usage.user_1'] = raw.replaceAll(
        '"seal":"',
        '"seal":"x',
      );
      final tamperedCounts = await usageStore.readCounts(userId: 'user_1');
      expect(tamperedCounts, isEmpty);
    },
  );
}
