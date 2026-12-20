import 'package:architecture/architecture.dart';
import 'package:flutter/widgets.dart';

/// Subscription / activation tier for the current account.
enum SubscriptionPlan {
  free('free'),
  pro('pro'),
  enterprise('enterprise');

  const SubscriptionPlan(this.id);

  final String id;

  static SubscriptionPlan fromId(String? value) {
    for (final plan in SubscriptionPlan.values) {
      if (plan.id == value) return plan;
    }
    return SubscriptionPlan.free;
  }
}

/// Paid capabilities that can be gated across features and routes.
enum PaidFeature {
  unlimitedItems('unlimited_items'),
  unlimitedBookmarks('unlimited_bookmarks'),
  unlimitedCollections('unlimited_collections'),
  documentExport('document_export'),
  cloudSync('cloud_sync'),
  multiAccount('multi_account');

  const PaidFeature(this.id);

  final String id;

  static PaidFeature? fromId(String value) {
    for (final feature in PaidFeature.values) {
      if (feature.id == value) return feature;
    }
    return null;
  }
}

/// Metered resources subject to per-plan usage quotas.
enum QuotaKey {
  items('items'),
  bookmarks('bookmarks'),
  collections('collections'),
  documents('documents');

  const QuotaKey(this.id);

  final String id;

  static QuotaKey? fromId(String value) {
    for (final key in QuotaKey.values) {
      if (key.id == value) return key;
    }
    return null;
  }
}

/// Snapshot of a single metered resource's quota and current consumption.
@immutable
class QuotaStatus {
  const QuotaStatus({
    required this.limit,
    required this.used,
  });

  /// Sentinel value for unlimited quotas.
  static const int unlimited = -1;

  /// Maximum allowed count, or [unlimited] (`-1`) when uncapped.
  final int limit;

  /// Current consumed count.
  final int used;

  bool get isUnlimited => limit < 0;

  int get remaining => isUnlimited ? -1 : (limit - used).clamp(0, limit);

  bool get isExceeded => !isUnlimited && used >= limit;

  bool canConsume([int amount = 1]) {
    if (amount <= 0) return true;
    if (isUnlimited) return true;
    return used + amount <= limit;
  }

  QuotaStatus copyWith({int? limit, int? used}) => QuotaStatus(
    limit: limit ?? this.limit,
    used: used ?? this.used,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuotaStatus && limit == other.limit && used == other.used;

  @override
  int get hashCode => Object.hash(limit, used);
}

/// Application-wide entitlements and usage-quota reader, consumable by any
/// current or future feature without coupling to `feature_activation`.
///
/// Implements [Listenable] so widgets can rebuild reactively via
/// `ListenableBuilder` when activation state or local usage changes.
abstract interface class EntitlementsReader implements Listenable {
  /// Active subscription tier for the current account.
  SubscriptionPlan get currentPlan;

  /// When the active paid plan expires, or `null` for free/lifetime plans.
  DateTime? get expiresAt;

  /// Whether entitlements are currently served from a signed offline cache
  /// within the grace period.
  bool get isOfflineGraceActive;

  /// Whether [feature] is unlocked by the current plan.
  bool hasFeature(PaidFeature feature);

  /// Extensible string-based feature check for future packages.
  bool hasFeatureId(String featureId);

  /// Current usage and limit for [key].
  QuotaStatus quotaFor(QuotaKey key);

  /// Extensible string-based quota lookup for future packages.
  QuotaStatus quotaForKey(String key);

  /// Whether consuming [amount] more units of [key] is allowed.
  bool canConsume(QuotaKey key, {int amount = 1});

  /// Extensible string-based quota check for future packages.
  bool canConsumeKey(String key, {int amount = 1});

  /// Synchronizes the exact local item count for [key] (e.g. from ObjectBox)
  /// so offline quota enforcement stays accurate without waiting for the server.
  void syncLocalUsage(QuotaKey key, int used);

  /// Extensible string-based local usage sync for future packages.
  void syncLocalUsageKey(String key, int used);

  /// Adjusts local usage by [delta] (e.g. `+1` on create, `-1` on delete)
  /// and notifies listeners immediately.
  void adjustLocalUsage(QuotaKey key, int delta);

  /// Extensible string-based local usage adjustment for future packages.
  void adjustLocalUsageKey(String key, int delta);

  /// Refreshes entitlements from the backend (or signed cache if offline).
  Future<void> refresh();

  /// Clears any locally cached entitlements for [userId] (e.g. on account removal).
  Future<void> clearAccountCache(String userId);
}

/// Metering semantics for a [QuotaKey].
enum QuotaMeteringMode {
  /// Reflects current live count of entities (increases on create, decreases on delete).
  activeCapacity,

  /// Monotonic cumulative counter (e.g. exports/prints) that never decreases on delete.
  cumulative,

  /// Monotonic counter that resets on a new calendar month (protected against clock rollback).
  monthly,
}

/// Returns the default [QuotaMeteringMode] for [key].
QuotaMeteringMode defaultQuotaMeteringMode(String key) => switch (key) {
  'documents' => QuotaMeteringMode.cumulative,
  _ => QuotaMeteringMode.activeCapacity,
};

/// Optional capability implemented by [EntitlementsReader] implementations
/// that support serialized, atomic reserve-execute-commit/rollback quota checks.
// Single-method capability interface for optional atomic quota support.
// ignore: one_member_abstracts
abstract interface class AtomicQuotaExecutor {
  Future<Result<T>> runWithQuotaKeyAtomic<T>({
    required String quotaKey,
    int amount = 1,
    required Future<Result<T>> Function() action,
  });
}

/// One-line domain-layer enforcement helpers for current and future UseCases.
extension EntitlementsGuard on EntitlementsReader {
  /// Returns `Ok(null)` if [amount] units of [key] can be consumed, or
  /// `Err(QuotaExceededFailure)` otherwise.
  Result<void> guardQuota(QuotaKey key, {int amount = 1}) =>
      guardQuotaKey(key.id, amount: amount);

  /// Extensible string-key version of [guardQuota] for future packages.
  Result<void> guardQuotaKey(String key, {int amount = 1}) {
    final status = quotaForKey(key);
    if (!status.canConsume(amount)) {
      return Err(
        QuotaExceededFailure(
          quotaKey: key,
          limit: status.limit,
          used: status.used,
        ),
      );
    }
    return const Ok<void>(null);
  }

  /// Atomically checks and reserves [amount] units of [key], executes [action],
  /// and commits usage on `Ok` or rolls back on `Err`/exception.
  Future<Result<T>> runWithQuota<T>({
    required QuotaKey key,
    int amount = 1,
    required Future<Result<T>> Function() action,
  }) => runWithQuotaKey<T>(
    quotaKey: key.id,
    amount: amount,
    action: action,
  );

  /// Convenience wrapper for UI actions returning `bool` (`true` = commit,
  /// `false` = rollback) without requiring `package:architecture` imports.
  Future<bool> runQuotaAction({
    required QuotaKey key,
    int amount = 1,
    required Future<bool> Function() action,
  }) async {
    final result = await runWithQuota<bool>(
      key: key,
      amount: amount,
      action: () async {
        final ok = await action();
        return ok ? const Ok<bool>(true) : const Err<bool>(UnknownFailure());
      },
    );
    return result is Ok<bool>;
  }

  /// Extensible string-key version of [runWithQuota].
  Future<Result<T>> runWithQuotaKey<T>({
    required String quotaKey,
    int amount = 1,
    required Future<Result<T>> Function() action,
  }) async {
    final Object self = this;
    if (self is AtomicQuotaExecutor) {
      return self.runWithQuotaKeyAtomic<T>(
        quotaKey: quotaKey,
        amount: amount,
        action: action,
      );
    }
    final guard = guardQuotaKey(quotaKey, amount: amount);
    if (guard case Err<void>(:final failure)) {
      return Err<T>(failure);
    }
    final result = await action();
    if (result case Ok<T>()) {
      adjustLocalUsageKey(quotaKey, amount);
    }
    return result;
  }

  /// Guards [action] behind [feature] entitlement check.
  Future<Result<T>> runWithFeature<T>({
    required PaidFeature feature,
    String requiredPlan = 'pro',
    required Future<Result<T>> Function() action,
  }) async {
    final guard = guardFeature(feature, requiredPlan: requiredPlan);
    if (guard case Err<void>(:final failure)) {
      return Err<T>(failure);
    }
    return action();
  }

  /// Returns `Ok(null)` if [feature] is unlocked, or `Err(FeatureLockedFailure)`.
  Result<void> guardFeature(
    PaidFeature feature, {
    String requiredPlan = 'pro',
  }) => guardFeatureId(feature.id, requiredPlan: requiredPlan);

  /// Extensible string-ID version of [guardFeature] for future packages.
  Result<void> guardFeatureId(
    String featureId, {
    String requiredPlan = 'pro',
  }) {
    if (!hasFeatureId(featureId)) {
      return Err(
        FeatureLockedFailure(
          featureId: featureId,
          requiredPlan: requiredPlan,
        ),
      );
    }
    return const Ok<void>(null);
  }

  /// Maximum number of simultaneous accounts allowed on the free plan.
  static const int freeMaxAccounts = 1;

  /// Returns `true` if another account can be added given [currentAccountCount].
  bool canAddAccount(int currentAccountCount) =>
      hasFeature(PaidFeature.multiAccount) ||
      currentAccountCount < freeMaxAccounts;

  /// Returns `Ok(null)` if another account can be added given
  /// [currentAccountCount], or `Err(FeatureLockedFailure)` otherwise.
  Result<void> guardAddAccount(int currentAccountCount) {
    if (!canAddAccount(currentAccountCount)) {
      return Err(
        FeatureLockedFailure(
          featureId: PaidFeature.multiAccount.id,
          requiredPlan: SubscriptionPlan.pro.id,
        ),
      );
    }
    return const Ok<void>(null);
  }
}

/// Descriptor contributed by an optional feature module so the Activation
/// screen displays only the usage quotas owned by currently enabled packages.
@immutable
class ActivationQuotaDescriptor {
  const ActivationQuotaDescriptor({
    required this.quotaKey,
    required this.labelBuilder,
    this.order = 100,
  });

  /// Stable quota identifier (e.g. `QuotaKey.documents.id`).
  final String quotaKey;

  /// Localized display label for the quota row in the Activation screen.
  final String Function(BuildContext context) labelBuilder;

  /// Relative sort order in the Usage Limits card (lower appears first).
  final int order;
}
