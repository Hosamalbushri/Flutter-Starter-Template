// fst:document:engine:start
import 'dart:convert';

import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';
// fst:document:engine:end

void main() {
  // fst:document:engine:start
  testWidgets(
    'UnifiedImportScreen renders empty state, schema guide, and commits preloaded CSV',
    (tester) async {
      final definition = ImportDefinition(
        targetDefinition: DocumentDefinition(
          id: 'sample_import',
          title: 'Sample Import',
          columns: [
            DocumentColumn.text(id: 'title', label: 'Title', isRequired: true),
          ],
        ),
      );

      final emptyConfig = UnifiedImportConfig(
        title: 'Import Items',
        importDefinition: definition,
        showQuotaBanner: false,
        onCommitImport:
            ({
              required bytes,
              required filePath,
              required format,
              required duplicatePolicy,
              required cancellationToken,
              required onProgress,
            }) async => const ImportResultReport(
              totalRead: 1,
              validCount: 1,
              invalidCount: 0,
              duplicateCount: 0,
              importedCount: 1,
              failedCount: 0,
            ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedImportScreen(config: emptyConfig),
        ),
      );
      await tester.pump();

      expect(find.text('Import Items'), findsAtLeastNWidgets(1));
      expect(find.text('CSV • XLSX • JSON'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Excel table layout example:'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      expect(find.text('title *'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.help_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Title'), findsAtLeastNWidgets(1));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      var committed = false;
      final csvConfig = UnifiedImportConfig(
        title: 'Import Items',
        importDefinition: definition,
        showQuotaBanner: false,
        initialFileName: 'items.csv',
        initialBytes: utf8.encode('Title\nFirst Item\n'),
        onCommitImport:
            ({
              required bytes,
              required filePath,
              required format,
              required duplicatePolicy,
              required cancellationToken,
              required onProgress,
            }) async {
              committed = true;
              return const ImportResultReport(
                totalRead: 1,
                validCount: 1,
                invalidCount: 0,
                duplicateCount: 0,
                importedCount: 1,
                failedCount: 0,
                createdIds: ['1'],
              );
            },
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedImportScreen(
            key: const ValueKey('csv-import'),
            config: csvConfig,
          ),
        ),
      );

      await tester.runAsync(() async {
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (find.text('items.csv').evaluate().isNotEmpty &&
              find.byIcon(Icons.check_rounded).evaluate().isNotEmpty) {
            break;
          }
        }
      });

      expect(find.text('items.csv'), findsOneWidget);
      expect(find.text('CSV'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.check_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(committed, isTrue);
    },
  );
  // fst:document:engine:end
}
