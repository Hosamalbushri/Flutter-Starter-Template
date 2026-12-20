import 'dart:async';
import 'dart:math' as math;

import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';

import '../data/datasources/device_fingerprint_service.dart';
import '../data/datasources/sealed_usage_store.dart';
import '../domain/entities/activation.dart';
import '../domain/repositories/activation_repository.dart';
import '../domain/usecases/get_entitlements.dart';

/// Live [EntitlementsReader] backed by `GetEntitlementsUseCase`, persisted
/// per-account signed cache, real-time expiration checks, HMAC-sealed usage
/// persistence, and serialized atomic quota enforcement.
@LazySingleton(as: EntitlementsReader)
class LiveEntitlementsReader extends ChangeNotifier
    implements EntitlementsReader, AtomicQuotaExecutor {
  LiveEntitlementsReader(
    this._getEntitlements,
    this._repository,
    this._tokenStore, [
    this._usageStore,
    this._deviceFingerprint,
  ]);

  final GetEntitlementsUseCase _getEntitlements;
  final ActivationRepository _repository;
  final AuthTokenStore _tokenStore;
  final SealedUsageStore? _usageStore;
  final DeviceFingerprintService? _deviceFingerprint;

  EntitlementsSnapshot _snapshot = EntitlementsSnapshot.freeDefaults();
  final Map<String, int> _localUsageOverrides = {};
  final Map<String, int> _reservedUsage = {};
  final Map<String, Completer<void>> _quotaLocks = {};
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
      _reservedUsage.clear();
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
    _reservedUsage.clear();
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
    final reserved = _reservedUsage[key] ?? 0;
    final effectiveBase = localUsed == null
        ? base.used
        : (defaultQuotaMeteringMode(key) == QuotaMeteringMode.activeCapacity
              ? localUsed
              : math.max(base.used, localUsed));
    return base.copyWith(used: effectiveBase + reserved);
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
    final mode = defaultQuotaMeteringMode(key);
    final nextValue = mode == QuotaMeteringMode.activeCapacity
        ? clamped
        : math.max(_localUsageOverrides[key] ?? 0, clamped);
    if (_localUsageOverrides[key] == nextValue) return;
    _localUsageOverrides[key] = nextValue;
    if (mode != QuotaMeteringMode.activeCapacity) {
      unawaited(_persistCumulativeUsage());
    }
    notifyListeners();
  }

  @override
  void adjustLocalUsage(QuotaKey key, int delta) =>
      adjustLocalUsageKey(key.id, delta);

  @override
  void adjustLocalUsageKey(String key, int delta) {
    final mode = defaultQuotaMeteringMode(key);
    if (delta < 0 && mode != QuotaMeteringMode.activeCapacity) {
      return;
    }
    final current = quotaForKey(key).used - (_reservedUsage[key] ?? 0);
    syncLocalUsageKey(key, current + delta);
  }

  @override
  Future<Result<T>> runWithQuotaKeyAtomic<T>({
    required String quotaKey,
    int amount = 1,
    required Future<Result<T>> Function() action,
  }) {
    final prev = _quotaLocks[quotaKey]?.future ?? Future<void>.value();
    final completer = Completer<void>();
    _quotaLocks[quotaKey] = completer;

    return prev.then((_) async {
      var reserved = false;
      try {
        final status = quotaForKey(quotaKey);
        if (!status.canConsume(amount)) {
          return Err<T>(
            QuotaExceededFailure(
              quotaKey: quotaKey,
              limit: status.limit,
              used: status.used,
            ),
          );
        }

        if (amount > 0) {
          _reservedUsage[quotaKey] = (_reservedUsage[quotaKey] ?? 0) + amount;
          reserved = true;
          notifyListeners();
        }

        final result = await action();
        if (result case Ok<T>()) {
          if (reserved) {
            final current =
                quotaForKey(quotaKey).used - (_reservedUsage[quotaKey] ?? 0);
            _reservedUsage[quotaKey] = math.max(
              0,
              (_reservedUsage[quotaKey] ?? 0) - amount,
            );
            reserved = false;
            _localUsageOverrides[quotaKey] = current + amount;
            if (defaultQuotaMeteringMode(quotaKey) !=
                QuotaMeteringMode.activeCapacity) {
              unawaited(_persistCumulativeUsage());
            }
            notifyListeners();
          }
        }
        return result;
      } finally {
        if (reserved) {
          _reservedUsage[quotaKey] = math.max(
            0,
            (_reservedUsage[quotaKey] ?? 0) - amount,
          );
          notifyListeners();
        }
        completer.complete();
        if (identical(_quotaLocks[quotaKey], completer)) {
          _quotaLocks.remove(quotaKey);
        }
      }
    });
  }

  Future<void> _persistCumulativeUsage() async {
    final store = _usageStore;
    if (store == null) return;
    final userId = _activeUserId ?? _tokenStore.activeAccountId ?? 'guest';
    final deviceId = await _deviceFingerprint?.getRawDeviceId() ?? '';
    final cumulativeCounts = <String, int>{
      for (final entry in _localUsageOverrides.entries)
        if (defaultQuotaMeteringMode(entry.key) !=
            QuotaMeteringMode.activeCapacity)
          entry.key: entry.value,
    };
    await store.saveCounts(
      userId: userId,
      counts: cumulativeCounts,
      deviceId: deviceId,
    );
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
      _reservedUsage.clear();
      _activeUserId = userId;
      notifyListeners();
    } else {
      _activeUserId = userId;
    }

    final store = _usageStore;
    if (store != null) {
      final deviceId = await _deviceFingerprint?.getRawDeviceId() ?? '';
      final persisted = await store.readCounts(
        userId: userId,
        deviceId: deviceId,
      );
      if (generation == _refreshGeneration &&
          (_tokenStore.activeAccountId ?? 'guest') == userId) {
        for (final entry in persisted.entries) {
          _localUsageOverrides[entry.key] = math.max(
            _localUsageOverrides[entry.key] ?? 0,
            entry.value,
          );
        }
      }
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
  Future<void> clearAccountCache(String userId) async {
    await _repository.clearCachedEntitlements(userId);
    await _usageStore?.clear(userId);
  }
}
