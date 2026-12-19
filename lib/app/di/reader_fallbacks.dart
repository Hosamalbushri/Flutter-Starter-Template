import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_contracts/shared_contracts.dart';

/// Registers Null-Object readers for the cross-feature data sources that the
/// bookmarks and collections features normally provide.
///
/// `home`'s dashboard reads bookmark stats and collection summaries through the
/// `shared_contracts` reader interfaces; the bookmarks/collections features own
/// the implementations. When `fst create --exclude-feature` drops those
/// features, these fallbacks keep `home` working with empty data instead of
/// failing to resolve the readers. Each registers only if the owning feature
/// didn't — when the feature is present, its real reader wins.
void registerReaderFallbacks(GetIt getIt) {
  if (!getIt.isRegistered<DashboardDataReader>()) {
    getIt.registerLazySingleton<DashboardDataReader>(
      NoOpDashboardDataReader.new,
    );
  }
  if (!getIt.isRegistered<BookmarkStatsReader>()) {
    getIt.registerLazySingleton<BookmarkStatsReader>(
      NoOpBookmarkStatsReader.new,
    );
  }
  if (!getIt.isRegistered<CollectionsReader>()) {
    getIt.registerLazySingleton<CollectionsReader>(NoOpCollectionsReader.new);
  }
  if (!getIt.isRegistered<BookmarkSummariesReader>()) {
    getIt.registerLazySingleton<BookmarkSummariesReader>(
      NoOpBookmarkSummariesReader.new,
    );
  }
  if (!getIt.isRegistered<EntitlementsReader>()) {
    getIt.registerLazySingleton<EntitlementsReader>(
      DefaultFreeEntitlementsReader.new,
    );
  }
}

/// A [DashboardDataReader] that reports an empty dashboard.
class NoOpDashboardDataReader extends DashboardDataReader {
  const NoOpDashboardDataReader();

  @override
  Future<Result<DashboardStats>> call([NoParams param = noParams]) async =>
      const Ok(DashboardStats());
}

/// A [BookmarkStatsReader] that reports no bookmarks.
class NoOpBookmarkStatsReader extends BookmarkStatsReader {
  const NoOpBookmarkStatsReader();

  @override
  Future<Result<BookmarkStats>> call([NoParams param = noParams]) async =>
      const Ok(BookmarkStats());
}

/// A [CollectionsReader] that reports no collections.
class NoOpCollectionsReader extends CollectionsReader {
  const NoOpCollectionsReader();

  @override
  Future<Result<List<CollectionSummary>>> call([
    NoParams param = noParams,
  ]) async => const Ok(<CollectionSummary>[]);
}

/// A [BookmarkSummariesReader] that reports no bookmarks.
class NoOpBookmarkSummariesReader extends BookmarkSummariesReader {
  const NoOpBookmarkSummariesReader();

  @override
  Future<Result<List<BookmarkSummary>>> call([
    NoParams param = noParams,
  ]) async => const Ok(<BookmarkSummary>[]);
}

/// Fallback [EntitlementsReader] used when `feature_activation` is excluded.
class DefaultFreeEntitlementsReader extends ChangeNotifier
    implements EntitlementsReader {
  static const Map<String, int> _defaultFreeLimits = {
    'bookmarks': 20,
    'collections': 5,
    'documents': 10,
  };

  final Map<String, int> _localUsage = {};

  @override
  SubscriptionPlan get currentPlan => SubscriptionPlan.free;

  @override
  DateTime? get expiresAt => null;

  @override
  bool get isOfflineGraceActive => false;

  @override
  bool hasFeature(PaidFeature feature) => false;

  @override
  bool hasFeatureId(String featureId) => false;

  @override
  QuotaStatus quotaFor(QuotaKey key) => quotaForKey(key.id);

  @override
  QuotaStatus quotaForKey(String key) => QuotaStatus(
    limit: _defaultFreeLimits[key] ?? QuotaStatus.unlimited,
    used: _localUsage[key] ?? 0,
  );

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
    if (_localUsage[key] == clamped) return;
    _localUsage[key] = clamped;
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
  Future<void> refresh() async {}

  @override
  Future<void> clearAccountCache(String userId) async {}
}
