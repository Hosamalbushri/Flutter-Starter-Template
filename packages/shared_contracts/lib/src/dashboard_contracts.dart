import 'package:architecture/architecture.dart';

/// Lightweight generic item projection for the home dashboard and shared widgets.
class DashboardItem {
  const DashboardItem({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.description = '',
    this.tags = const [],
    this.imageUrls = const [],
    this.routePath,
  });

  final String id;
  final String title;
  final String subtitle;
  final String description;
  final List<String> tags;
  final List<String> imageUrls;
  final String? routePath;

  /// The first `http`/`https` image URL from [imageUrls], or `null` if none.
  String? get fallbackThumbnailUrl {
    for (final imageUrl in imageUrls) {
      final uri = Uri.tryParse(imageUrl);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        return imageUrl;
      }
    }
    return null;
  }
}

/// Lightweight generic category/group projection for the home dashboard.
class DashboardCategory {
  const DashboardCategory({
    required this.id,
    required this.name,
    required this.iconToken,
    required this.color,
    required this.itemCount,
    this.routePath,
  });

  final String id;
  final String name;
  final String iconToken;
  final int color;
  final int itemCount;
  final String? routePath;
}

/// Aggregate figures and recent entries consumed by the home dashboard.
class DashboardStats {
  const DashboardStats({
    this.totalItems = 0,
    this.recentItemsCount = 0,
    this.uniqueTags = 0,
    this.recentItems = const [],
    this.categories = const [],
  });

  final int totalItems;
  final int recentItemsCount;
  final int uniqueTags;
  final List<DashboardItem> recentItems;
  final List<DashboardCategory> categories;
}

/// Reads aggregate dashboard data. Any primary feature module can implement
/// this contract without coupling `feature_home` to a specific domain.
abstract class DashboardDataReader extends NoParamUseCase<DashboardStats> {
  const DashboardDataReader();
}
