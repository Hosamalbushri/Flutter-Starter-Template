import 'dart:convert';

import 'package:feature_bookmarks/src/domain/entities/bookmark.dart';
import 'package:feature_bookmarks/src/presentation/widgets/bookmarks_print_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'BookmarksPrintHelper.buildPdfBytes generates valid PDF bytes',
    () async {
      final now = DateTime.utc(2026, 11, 30);
      final bookmarks = [
        Bookmark(
          id: 'b1',
          title: 'Flutter Docs',
          url: 'https://docs.flutter.dev',
          description: 'Official documentation',
          tags: const ['flutter', 'dart'],
          createdAt: now,
          updatedAt: now,
        ),
        Bookmark(
          id: 'b2',
          title: 'توثيق فلاتر',
          url: 'https://flutter.dev',
          description: 'مرجع عربي',
          tags: const ['تطوير'],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final bytes = await BookmarksPrintHelper.buildPdfBytes(
        bookmarks: bookmarks,
        reportTitle: 'Bookmarks Report',
        titleColumnLabel: 'Title',
        urlColumnLabel: 'URL',
        tagsColumnLabel: 'Tags',
        dateColumnLabel: 'Date',
      );

      expect(bytes.length, greaterThan(100));
      expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    },
  );
}
