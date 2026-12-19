// fst:document:engine:start
import 'dart:async';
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

  testWidgets(
    'UnifiedImportScreen re-attaches to background import task progress when reopened',
    (tester) async {
      final completer = Completer<ImportResultReport>();
      final def = ImportDefinition(
        targetDefinition: DocumentDefinition(
          id: 'bg_test_def',
          title: 'BG Test',
          columns: [
            DocumentColumn.text(id: 'sku', label: 'SKU', isRequired: true),
          ],
        ),
      );

      final config = UnifiedImportConfig(
        title: 'BG Import',
        taskKey: 'bg_reattach_key',
        importDefinition: def,
        showQuotaBanner: false,
        initialBytes: 'sku\nA1\n'.codeUnits,
        initialFileName: 'bg.csv',
        onCommitImport:
            ({
              required bytes,
              required filePath,
              required format,
              required duplicatePolicy,
              required cancellationToken,
              required onProgress,
            }) {
              onProgress(
                const DocumentProgress(
                  current: 50,
                  total: 100,
                  phase: DocumentPhase.committing,
                  message: 'Halfway imported',
                ),
              );
              return completer.future;
            },
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => UnifiedImportHelper.openImport(
                  context,
                  config: config,
                ),
                child: const Text('Open Import'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Import'));
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          await tester.pump();
          if (find.byIcon(Icons.check_rounded).evaluate().isNotEmpty) break;
        }
      });

      // Start import, then continue in background (pop UnifiedImportScreen).
      await tester.tap(find.byIcon(Icons.check_rounded));
      await tester.pump();
      expect(find.text('Halfway imported'), findsOneWidget);

      final bgBtn = find.ancestor(
        of: find.byType(LinearProgressIndicator),
        matching: find.byType(Card),
      );
      final continueBtn = find
          .descendant(
            of: bgBtn.evaluate().isNotEmpty
                ? bgBtn
                : find.byType(UnifiedImportScreen),
            matching: find.byType(OutlinedButton),
          )
          .first;
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Open Import'), findsOneWidget);

      // Reopen UnifiedImportScreen -> should still show live progress!
      await tester.tap(find.text('Open Import'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Halfway imported'), findsOneWidget);

      // Complete background task while reopened -> shows report!
      completer.complete(
        const ImportResultReport(
          totalRead: 1,
          validCount: 1,
          invalidCount: 0,
          duplicateCount: 0,
          importedCount: 1,
          failedCount: 0,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      UnifiedImportTaskManager.instance.clearTask('bg_reattach_key');
    },
  );
  // fst:document:engine:end
}
