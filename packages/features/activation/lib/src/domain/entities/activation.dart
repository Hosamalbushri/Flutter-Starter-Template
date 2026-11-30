import 'package:shared_contracts/shared_contracts.dart';

/// Domain snapshot of a user's active plan, unlocked features, and quotas.
class EntitlementsSnapshot {
  const EntitlementsSnapshot({
    required this.plan,
    required this.features,
    required this.quotas,
    this.expiresAt,
    this.issuedAt,
    this.isOfflineGraceActive = false,
  });

  factory EntitlementsSnapshot.freeDefaults() => const EntitlementsSnapshot(
    plan: SubscriptionPlan.free,
    features: <PaidFeature>{},
    quotas: <QuotaKey, QuotaStatus>{
      QuotaKey.bookmarks: QuotaStatus(limit: 20, used: 0),
      QuotaKey.collections: QuotaStatus(limit: 5, used: 0),
      QuotaKey.documents: QuotaStatus(limit: 10, used: 0),
    },
  );

  final SubscriptionPlan plan;
  final Set<PaidFeature> features;
  final Map<QuotaKey, QuotaStatus> quotas;
  final DateTime? expiresAt;
  final DateTime? issuedAt;
  final bool isOfflineGraceActive;

  bool hasFeature(PaidFeature feature) => features.contains(feature);

  QuotaStatus quotaFor(QuotaKey key) =>
      quotas[key] ?? const QuotaStatus(limit: QuotaStatus.unlimited, used: 0);
}
