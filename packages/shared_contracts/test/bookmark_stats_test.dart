import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';

void main() {
  group('BookmarkSummary.fallbackThumbnailUrl', () {
    test('returns first http or https URL', () {
      const summary = BookmarkSummary(
        id: '1',
        title: 'Test',
        url: 'https://example.com',
        description: 'Desc',
        tags: ['dart'],
        imageUrls: ['file:///local.png', 'https://cdn.example.com/a.png'],
      );

      expect(summary.fallbackThumbnailUrl, 'https://cdn.example.com/a.png');
    });

    test('returns null when no http or https URL exists', () {
      const summary = BookmarkSummary(
        id: '1',
        title: 'Test',
        url: 'https://example.com',
        description: 'Desc',
        tags: [],
        imageUrls: ['file:///local.png'],
      );

      expect(summary.fallbackThumbnailUrl, isNull);
    });
  });

  test('BookmarkStats defaults to zero counts and empty recentItems', () {
    const stats = BookmarkStats();

    expect(stats.total, 0);
    expect(stats.recent, 0);
    expect(stats.uniqueTags, 0);
    expect(stats.recentItems, isEmpty);
  });
}
