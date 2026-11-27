import 'package:document_engine/document_engine.dart';

/// Target schema definition for importing Collections from CSV, XLSX, or JSON.
DocumentDefinition createCollectionsDocumentDefinition() {
  return DocumentDefinition(
    id: 'collections_schema',
    title: 'Collections Import Schema',
    columns: [
      DocumentColumn.text(
        id: 'name',
        label: 'Name',
        isRequired: true,
        isUnique: true,
        description: 'Unique collection name.',
        exampleValue: 'Mobile Development',
        supportedAliases: const [
          'collection_name',
          'title',
          'اسم المجموعة',
          'الاسم',
        ],
      ),
      DocumentColumn.text(
        id: 'icon',
        label: 'Icon',
        description: 'Icon token or name (e.g. folder, star, book).',
        exampleValue: 'folder',
        supportedAliases: const ['icon_token', 'الأيقونة'],
      ),
      DocumentColumn.integer(
        id: 'color',
        label: 'Color',
        description: 'ARGB color integer value (e.g. 4280391411).',
        exampleValue: '4280391411',
        supportedAliases: const ['color_argb', 'اللون'],
      ),
      DocumentColumn.text(
        id: 'bookmarkIds',
        label: 'Bookmark IDs',
        description: 'Comma-separated IDs of bookmarks in this collection.',
        exampleValue: 'bmk_1, bmk_2',
        supportedAliases: const ['bookmarks', 'bookmark_ids', 'الإشارات'],
      ),
    ],
  );
}

/// Pre-configured [ImportDefinition] for Collections.
ImportDefinition createCollectionsImportDefinition({
  bool allowPartial = true,
  int? maxRows,
}) {
  return ImportDefinition(
    targetDefinition: createCollectionsDocumentDefinition(),
    columnMappings: const {
      'collection_name': 'name',
      'title': 'name',
      'اسم المجموعة': 'name',
      'الاسم': 'name',
      'icon_token': 'icon',
      'الأيقونة': 'icon',
      'color_argb': 'color',
      'اللون': 'color',
      'bookmarks': 'bookmarkIds',
      'bookmark_ids': 'bookmarkIds',
      'الإشارات': 'bookmarkIds',
    },
    allowPartial: allowPartial,
    maxRows: maxRows,
  );
}
