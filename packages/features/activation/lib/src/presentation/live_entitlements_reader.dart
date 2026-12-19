import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';

import '../domain/entities/activation.dart';
import '../domain/repositories/activation_repository.dart';
import '../domain/usecases/get_entitlements.dart';

/// Live [EntitlementsReader] backed by [GetEntitlementsUseCase], persisted
/// per-account signed cache, real-time expiration checks, and local usage
/// overrides for offline accuracy.
@LazySingleton(as: EntitlementsReader)
class LiveEntitlementsReader extends ChangeNotifier
    implements EntitlementsReader {
  LiveEntitlementsReader(
    this._getEntitlements,
    this._repository,
    this._tokenStore,
  );

  final GetEntitlementsUseCase _getEntitlements;
  final ActivationRepository _repository;
  final AuthTokenStore _tokenStore;

  EntitlementsSnapshot _snapshot = EntitlementsSnapshot.freeDefaults();
  final Map<String, int> _localUsageOverrides = {};
  String? _activeUserId;
  int _refreshGeneration = 0;

  bool get _isExpired {
    final exp = _snapshot.expiresAt;
    return exp != null && DateTime.now().toUtc().isAfter(exp.toUtc());
  }

  /// Replaces the in-memory snapshot immediately (e.g. after license redeem)
  /// and notifies all listeners. Local usage overrides are preserved for the
  /// same account and cleared only when switching accounts.
  void updateSnapshot(EntitlementsSnapshot snapshot, {String? userId}) {
    if (userId != null && _activeUserId != null && userId != _activeUserId) {
      _localUsageOverrides.clear();
    }
    if (userId != null) {
      _activeUserId = userId;
    }
    _snapshot = snapshot;
    notifyListeners();
  }

  /// Resets to free defaults when no user is signed in.
  void resetToFree() {
    _refreshGeneration++;
    _snapshot = EntitlementsSnapshot.freeDefaults();
    _activeUserId = null;
    _localUsageOverrides.clear();
    notifyListeners();
  }

  @override
  SubscriptionPlan get currentPlan =>
      _isExpired ? SubscriptionPlan.free : _snapshot.plan;

  @override
  DateTime? get expiresAt => _isExpired ? null : _snapshot.expiresAt;

  @override
  bool get isOfflineGraceActive =>
      !_isExpired && _snapshot.isOfflineGraceActive;

  @override
  bool hasFeature(PaidFeature feature) =>
      !_isExpired && _snapshot.hasFeature(feature);

  @override
  bool hasFeatureId(String featureId) =>
      !_isExpired && _snapshot.features.any((f) => f.id == featureId);

  @override
  QuotaStatus quotaFor(QuotaKey key) => quotaForKey(key.id);

  @override
  QuotaStatus quotaForKey(String key) {
    final parsed = QuotaKey.fromId(key);
    final activeSnapshot = _isExpired
        ? EntitlementsSnapshot.freeDefaults()
        : _snapshot;
    final base = parsed != null
        ? activeSnapshot.quotaFor(parsed)
        : const QuotaStatus(limit: QuotaStatus.unlimited, used: 0);
    final localUsed = _localUsageOverrides[key];
    if (localUsed == null) return base;
    return base.copyWith(used: localUsed);
  }

  @override
  bool canConsume(QuotaKey key, {int amount = 1}) =>
      quotaFor(key).canConsume(amount);

  @override
  bool canConsumeKey(String key, {int amount = 1}) =>
      quotaForKey(key).canConsume(amount);

  @override
  void syncLocalUsage(QuotaKey key, int used) =>
      syncLocalUsageKey(key.id, used);

  @override
  void syncLocalUsageKey(String key, int used) {
    final clamped = used < 0 ? 0 : used;
    if (_localUsageOverrides[key] == clamped) return;
    _localUsageOverrides[key] = clamped;
    notifyListeners();
  }

  @override
  void adjustLocalUsage(QuotaKey key, int delta) =>
      adjustLocalUsageKey(key.id, delta);

  @override
  void adjustLocalUsageKey(String key, int delta) {
    final current = quotaForKey(key).used;
    syncLocalUsageKey(key, current + delta);
  }

  @override
  Future<void> refresh() async {
    final userId = _tokenStore.activeAccountId ?? 'guest';
    final generation = ++_refreshGeneration;
    if (_activeUserId != null && _activeUserId != userId) {
      // Invalidate the previous account's in-memory snapshot and usage
      // overrides synchronously before awaiting I/O so an offline switch or
      // failed refresh can never leak the previous account's capabilities.
      _snapshot = EntitlementsSnapshot.freeDefaults();
      _localUsageOverrides.clear();
      _activeUserId = userId;
      notifyListeners();
    } else {
      _activeUserId = userId;
    }

    final result = await _getEntitlements(userId);
    // Discard stale responses if another refresh started or the active account
    // changed while the request was in flight.
    final currentUserId = _tokenStore.activeAccountId ?? 'guest';
    if (generation != _refreshGeneration || currentUserId != userId) {
      return;
    }
    if (result case Ok<EntitlementsSnapshot>(:final value)) {
      updateSnapshot(value, userId: userId);
    }
  }

  @override
  Future<void> clearAccountCache(String userId) =>
      _repository.clearCachedEntitlements(userId);
}
