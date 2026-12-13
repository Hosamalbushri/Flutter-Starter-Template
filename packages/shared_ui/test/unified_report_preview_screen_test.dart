// fst:document:engine:start
import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:printing/printing.dart';
import 'package:shared_ui/shared_ui.dart';
// fst:document:engine:end

void main() {
  // fst:document:engine:start
  testWidgets(
    'UnifiedReportPreviewScreen renders preview, options toolbar, and action bar',
    (tester) async {
      final dataset = DocumentDataset(
        definition: DocumentDefinition(
          id: 'sample_doc',
          title: 'Sample Report',
          columns: [
            DocumentColumn.text(id: 'name', label: 'Name'),
            DocumentColumn.text(id: 'status', label: 'Status'),
          ],
        ),
        rows: [
          DocumentRow(
            index: 0,
            cells: const {
              'name': TextDocumentValue('Alpha'),
              'status': TextDocumentValue('Active'),
            },
          ),
        ],
      );

      final config = UnifiedPrintConfig(
        title: 'Sample Print',
        fileNamePrefix: 'sample_report',
        dataset: dataset,
        showQuotaBanner: false,
        enableThermalPrint: true,
        reportDefinition: ReportDefinition(
          id: 'sample_report',
          title: 'Sample Report',
          columns: dataset.definition.columns,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedReportPreviewScreen(config: config),
        ),
      );

      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
          if (find.byType(PdfPreview).evaluate().isNotEmpty) break;
        }
      });

      expect(find.text('Sample Print'), findsOneWidget);
      expect(find.byType(PdfPreview), findsOneWidget);
      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
      expect(find.text('CSV'), findsOneWidget);
      expect(find.text('XLSX'), findsOneWidget);
      expect(find.text('JSON'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Table'), findsOneWidget);
      expect(find.text('Compact'), findsOneWidget);
      expect(find.text('Cards'), findsOneWidget);

      await tester.tap(find.text('Cards'));
      await tester.pump();
      await tester.tap(find.text('Apply to Preview'));
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
          if (find.byType(PdfPreview).evaluate().isNotEmpty) break;
        }
      });
      expect(find.byType(PdfPreview), findsOneWidget);
    },
  );

  testWidgets(
    'UnifiedReportPreviewScreen caps preview rows for large datasets and shows notice',
    (tester) async {
      final dataset = DocumentDataset(
        definition: DocumentDefinition(
          id: 'large_doc',
          title: 'Large Report',
          columns: [
            DocumentColumn.text(id: 'name', label: 'Name'),
          ],
        ),
        rows: [
          for (var i = 0; i < 300; i++)
            DocumentRow(
              index: i,
              cells: {'name': TextDocumentValue('Row $i')},
            ),
        ],
      );

      final config = UnifiedPrintConfig(
        title: 'Large Print',
        fileNamePrefix: 'large_report',
        dataset: dataset,
        maxPreviewRows: 50,
        showQuotaBanner: false,
        reportDefinition: ReportDefinition(
          id: 'large_report',
          title: 'Large Report',
          columns: dataset.definition.columns,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedReportPreviewScreen(config: config),
        ),
      );

      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
          if (find.byType(PdfPreview).evaluate().isNotEmpty) break;
        }
      });

      expect(find.byType(PdfPreview), findsOneWidget);
      expect(
        find.text(
          'Previewing first 50 of 300 rows (all rows included on print & export)',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'UnifiedReportPreviewScreen shows error with retry when datasetBuilder fails and recovers',
    (tester) async {
      var attempts = 0;
      final dataset = DocumentDataset(
        definition: DocumentDefinition(
          id: 'retry_doc',
          title: 'Retry Report',
          columns: [DocumentColumn.text(id: 'name', label: 'Name')],
        ),
        rows: [
          DocumentRow(
            index: 0,
            cells: const {'name': TextDocumentValue('Recovered')},
          ),
        ],
      );

      final config = UnifiedPrintConfig(
        title: 'Retry Print',
        fileNamePrefix: 'unsafe/name: report*?',
        showQuotaBanner: false,
        datasetBuilder: (_) async {
          attempts++;
          if (attempts == 1) {
            throw StateError('Network timeout');
          }
          return dataset;
        },
        reportDefinition: ReportDefinition(
          id: 'retry_report',
          title: 'Retry Report',
          columns: dataset.definition.columns,
        ),
      );
      expect(config.safeFileNamePrefix, 'unsafe_name_report');

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedReportPreviewScreen(config: config),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(AppErrorView), findsOneWidget);

      await tester.tap(find.byIcon(Icons.refresh_rounded).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
          if (find.byType(PdfPreview).evaluate().isNotEmpty) break;
        }
      });

      expect(find.byType(PdfPreview), findsOneWidget);
      expect(attempts, 2);
    },
  );

  testWidgets(
    'UnifiedReportPreviewScreen shows empty state when datasetBuilder returns 0 rows',
    (tester) async {
      final emptyDataset = DocumentDataset(
        definition: DocumentDefinition(
          id: 'empty_doc',
          title: 'Empty Report',
          columns: [DocumentColumn.text(id: 'name', label: 'Name')],
        ),
        rows: const [],
      );

      final config = UnifiedPrintConfig(
        title: 'Empty Print',
        fileNamePrefix: 'empty_report',
        emptyMessage: 'No records available to print.',
        showQuotaBanner: false,
        datasetBuilder: (_) async => emptyDataset,
        reportDefinition: ReportDefinition(
          id: 'empty_report',
          title: 'Empty Report',
          columns: emptyDataset.definition.columns,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedReportPreviewScreen(config: config),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('No records available to print.'), findsOneWidget);
      expect(find.byType(PdfPreview), findsNothing);
    },
  );

  testWidgets(
    'UnifiedReportPreviewScreen applies UnifiedPrintHelper.settingsResolver',
    (tester) async {
      addTearDown(() => UnifiedPrintHelper.settingsResolver = null);
      var resolverCalled = false;
      UnifiedPrintHelper.settingsResolver = () {
        resolverCalled = true;
        return const DocumentEngineSettings(
          headerRightText: 'Global Right',
          footerText: 'Global Footer',
          fontFamily: 'helvetica',
          pageSize: PdfPageSize.a5,
        );
      };

      final (definition, dataset) = ReferenceReportFixtures.createSalesReport();
      final config = UnifiedPrintConfig(
        title: 'Resolved Settings Print',
        fileNamePrefix: 'resolved_settings',
        showQuotaBanner: false,
        dataset: dataset,
        reportDefinition: definition,
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UnifiedReportPreviewScreen(config: config),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (find.byType(PdfPreview).evaluate().isNotEmpty) break;
        }
      });

      expect(resolverCalled, isTrue);
      expect(find.byType(PdfPreview), findsOneWidget);
    },
  );
  // fst:document:engine:end
}
