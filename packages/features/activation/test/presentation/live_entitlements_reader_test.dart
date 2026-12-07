import 'dart:async';

import 'package:architecture/architecture.dart';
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

void main() {
  late _MockGetEntitlementsUseCase getEntitlements;
  late _MockActivationRepository repository;
  late _MockAuthTokenStore tokenStore;
  late LiveEntitlementsReader reader;

  const proSnapshot = EntitlementsSnapshot(
    plan: SubscriptionPlan.pro,
    features: {PaidFeature.cloudSync, PaidFeature.multiAccount},
    quotas: {
      QuotaKey.bookmarks: QuotaStatus(limit: QuotaStatus.unlimited, used: 0),
    },
  );

  final freeSnapshot = EntitlementsSnapshot.freeDefaults();

  setUp(() {
    getEntitlements = _MockGetEntitlementsUseCase();
    repository = _MockActivationRepository();
    tokenStore = _MockAuthTokenStore();
    reader = LiveEntitlementsReader(getEntitlements, repository, tokenStore);
  });

  test(
    'switching from premium to free invalidates previous snapshot and usage '
    'overrides immediately, even before refresh completes',
    () async {
      when(() => tokenStore.activeAccountId).thenReturn('pro-user');
      when(
        () => getEntitlements('pro-user'),
      ).thenAnswer((_) async => const Ok(proSnapshot));

      await reader.refresh();
      reader.syncLocalUsage(QuotaKey.bookmarks, 42);
      expect(reader.currentPlan, SubscriptionPlan.pro);
      expect(reader.hasFeature(PaidFeature.cloudSync), isTrue);
      expect(reader.quotaFor(QuotaKey.bookmarks).used, 42);

      // Switch to free-user whose refresh is still in flight.
      when(() => tokenStore.activeAccountId).thenReturn('free-user');
      final completer = Completer<Result<EntitlementsSnapshot>>();
      when(
        () => getEntitlements('free-user'),
      ).thenAnswer((_) => completer.future);

      final switchRefresh = reader.refresh();

      // Synchronously invalidated before network/cache I/O resolves.
      expect(reader.currentPlan, SubscriptionPlan.free);
      expect(reader.hasFeature(PaidFeature.cloudSync), isFalse);
      expect(reader.quotaFor(QuotaKey.bookmarks).used, 0);

      completer.complete(Ok(freeSnapshot));
      await switchRefresh;

      expect(reader.currentPlan, SubscriptionPlan.free);
      expect(reader.hasFeature(PaidFeature.cloudSync), isFalse);
    },
  );

  test(
    'offline account switch with refresh failure never retains previous '
    'account premium features',
    () async {
      when(() => tokenStore.activeAccountId).thenReturn('pro-user');
      when(
        () => getEntitlements('pro-user'),
      ).thenAnswer((_) async => const Ok(proSnapshot));

      await reader.refresh();
      expect(reader.currentPlan, SubscriptionPlan.pro);

      when(() => tokenStore.activeAccountId).thenReturn('offline-free-user');
      when(() => getEntitlements('offline-free-user')).thenAnswer(
        (_) async => const Err(UnknownFailure('Offline and no cache')),
      );

      await reader.refresh();

      expect(reader.currentPlan, SubscriptionPlan.free);
      expect(reader.hasFeature(PaidFeature.cloudSync), isFalse);
      expect(reader.hasFeature(PaidFeature.multiAccount), isFalse);
    },
  );

  test(
    'late entitlement response from previous account cannot overwrite new '
    'account entitlement state',
    () async {
      final proCompleter = Completer<Result<EntitlementsSnapshot>>();
      when(() => tokenStore.activeAccountId).thenReturn('pro-user');
      when(
        () => getEntitlements('pro-user'),
      ).thenAnswer((_) => proCompleter.future);

      final proRefresh = reader.refresh();

      // User switches to free-user before pro-user's response arrives.
      when(() => tokenStore.activeAccountId).thenReturn('free-user');
      when(
        () => getEntitlements('free-user'),
      ).thenAnswer((_) async => Ok(freeSnapshot));

      await reader.refresh();
      expect(reader.currentPlan, SubscriptionPlan.free);

      // Now pro-user's late response arrives.
      proCompleter.complete(const Ok(proSnapshot));
      await proRefresh;

      expect(reader.currentPlan, SubscriptionPlan.free);
      expect(reader.hasFeature(PaidFeature.cloudSync), isFalse);
    },
  );
}
