import 'dart:convert';

import 'package:document_engine/document_engine.dart';
import 'package:feature_document_center/src/presentation/widgets/guided_import_wizard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';

void main() {
  testWidgets('shows quoted CSV headers intact in the mapping preview', (
    tester,
  ) async {
    final delegate = _WizardTestDelegate();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: GuidedImportWizard(
              delegate: delegate,
              initialFileName: 'quoted.csv',
              initialBytes: utf8.encode(
                '"name,with comma",url\nExample,https://example.com\n',
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('name,with comma'), findsOneWidget);
    expect(find.text('url'), findsOneWidget);
    expect(find.text('"name'), findsNothing);
  });
}

class _WizardTestDelegate implements DocumentImportDelegate {
  @override
  String get datasetId => 'wizard-test';

  @override
  String get datasetLabel => 'Wizard test';

  @override
  ImportDefinition get importDefinition => ImportDefinition(
    targetDefinition: DocumentDefinition(
      id: 'wizard-test',
      title: 'Wizard test',
      columns: [
        DocumentColumn.text(
          id: 'name',
          label: 'Name',
          isRequired: true,
          supportedAliases: const ['name,with comma'],
        ),
        DocumentColumn.text(id: 'url', label: 'URL'),
      ],
    ),
  );

  @override
  Future<ImportResultReport> executeImport({
    required List<DocumentRow> validRows,
    required DuplicatePolicy duplicatePolicy,
    CancellationToken? cancellationToken,
  }) async => const ImportResultReport(
    totalRead: 0,
    validCount: 0,
    invalidCount: 0,
    duplicateCount: 0,
    importedCount: 0,
    failedCount: 0,
  );
}
