import 'package:document_engine/document_engine.dart';

import 'bookmark_url_validator.dart';

/// Target schema definition for importing Bookmarks from CSV, XLSX, or JSON.
DocumentDefinition createBookmarksDocumentDefinition() {
  return DocumentDefinition(
    id: 'bookmarks_schema',
    title: 'Bookmarks Import Schema',
    columns: [
      DocumentColumn.text(
        id: 'title',
        label: 'Title',
        isRequired: true,
        description: 'Bookmark title or display name.',
        exampleValue: 'Flutter Documentation',
        supportedAliases: const ['name', 'عنوان', 'الاسم', 'bookmark_title'],
      ),
      DocumentColumn.text(
        id: 'url',
        label: 'URL',
        isRequired: true,
        isUnique: true,
        description: 'Valid web address starting with http:// or https://.',
        exampleValue: 'https://flutter.dev',
        validator: (value) => validateBookmarkUrl(value.displayValue),
        supportedAliases: const [
          'link',
          'uri',
          'website',
          'الرابط',
          'bookmark_url',
        ],
      ),
      DocumentColumn.text(
        id: 'description',
        label: 'Description',
        description: 'Detailed overview or notes about the bookmark.',
        exampleValue: 'Official Flutter framework portal and reference.',
        supportedAliases: const ['desc', 'details', 'الوصف'],
      ),
      DocumentColumn.text(
        id: 'tags',
        label: 'Tags',
        description: 'Comma-separated labels or tags.',
        exampleValue: 'flutter, mobile, dart',
        supportedAliases: const ['tag', 'الوسوم', 'keywords'],
      ),
      DocumentColumn.text(
        id: 'imageUrls',
        label: 'Image URLs',
        description: 'Comma-separated HTTP/HTTPS image links.',
        exampleValue: 'https://flutter.dev/logo.png',
        validator: _validateImportedImageUrls,
        supportedAliases: const ['images', 'image', 'الصور'],
      ),
      DocumentColumn.text(
        id: 'videoUrl',
        label: 'Video URL',
        description: 'HTTP/HTTPS video link.',
        exampleValue: 'https://youtube.com/watch?v=example',
        validator: _validateImportedVideoUrl,
        supportedAliases: const ['video', 'الفيديو'],
      ),
      DocumentColumn.text(
        id: 'collection',
        label: 'Collection',
        description: 'Target collection name to categorize this bookmark.',
        exampleValue: 'Developer Resources',
        supportedAliases: const [
          'collection_name',
          'collection_id',
          'المجموعة',
          'folder',
        ],
      ),
    ],
  );
}

String? _validateImportedImageUrls(DocumentValue value) {
  final raw = value.displayValue.trim();
  if (raw.isEmpty) return null;

  final urls = raw
      .split(RegExp('[,;]'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty);
  for (final url in urls) {
    if (!_isSafeRemoteMediaUrl(url)) {
      return 'Imported image attachments must be valid HTTP or HTTPS URLs.';
    }
  }
  return null;
}

String? _validateImportedVideoUrl(DocumentValue value) {
  final raw = value.displayValue.trim();
  if (raw.isEmpty || _isSafeRemoteMediaUrl(raw)) return null;
  return 'Imported video attachments must be valid HTTP or HTTPS URLs.';
}

bool _isSafeRemoteMediaUrl(String raw) {
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.userInfo.isNotEmpty || uri.host.isEmpty) return false;
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'http' || scheme == 'https';
}

/// Pre-configured [ImportDefinition] for Bookmarks.
ImportDefinition createBookmarksImportDefinition({
  bool allowPartial = true,
  int? maxRows,
}) {
  return ImportDefinition(
    targetDefinition: createBookmarksDocumentDefinition(),
    columnMappings: const {
      'name': 'title',
      'عنوان': 'title',
      'الاسم': 'title',
      'bookmark_title': 'title',
      'link': 'url',
      'uri': 'url',
      'website': 'url',
      'الرابط': 'url',
      'bookmark_url': 'url',
      'desc': 'description',
      'details': 'description',
      'الوصف': 'description',
      'tag': 'tags',
      'الوسوم': 'tags',
      'keywords': 'tags',
      'images': 'imageUrls',
      'image': 'imageUrls',
      'الصور': 'imageUrls',
      'video': 'videoUrl',
      'الفيديو': 'videoUrl',
      'collection_name': 'collection',
      'collection_id': 'collection',
      'المجموعة': 'collection',
      'folder': 'collection',
    },
    allowPartial: allowPartial,
    maxRows: maxRows,
  );
}
