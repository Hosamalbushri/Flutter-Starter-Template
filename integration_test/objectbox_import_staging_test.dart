import 'dart:io';

import 'package:database/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ObjectBox import staging is invisible until atomic promotion', (
    tester,
  ) async {
    final directory = await Directory.systemTemp.createTemp(
      'objectbox-import-staging-',
    );
    final store = await openStore(directory: directory.path);
    final atomic = ObjectBoxAtomicWriteCoordinator(store);
    final staging = ObjectBoxImportStaging(
      store: store,
      atomic: atomic,
      jobId: 'device-staging-test',
    );
    final bookmarks = store.box<BookmarkEntity>();
    final stagedRows = store.box<ImportStagedRowEntity>();

    try {
      await staging.saveJsonRows(['first', 'second']);
      expect(bookmarks.count(), 0);
      expect(stagedRows.count(), 2);

      await staging.commit((row) {
        bookmarks.put(
          BookmarkEntity(
            uuid: row,
            title: row,
            url: 'https://example.com/$row',
            description: '',
            tags: const [],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
      });
      expect(bookmarks.count(), 2);
      expect(stagedRows.count(), 0);

      await staging.saveJsonRows(['rollback-first', 'rollback-second']);
      await expectLater(
        staging.commit((row) {
          if (row == 'rollback-second') {
            throw StateError('injected promotion failure');
          }
          bookmarks.put(
            BookmarkEntity(
              uuid: row,
              title: row,
              url: 'https://example.com/$row',
              description: '',
              tags: const [],
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
          );
        }),
        throwsStateError,
      );
      expect(bookmarks.count(), 2);
      expect(stagedRows.count(), 2);
    } finally {
      store.close();
      await directory.delete(recursive: true);
    }
  });
}
