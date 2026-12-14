import 'dart:convert';

import 'package:document_engine/document_engine.dart';
import 'package:test/test.dart';

void main() {
  group('PdfReportRenderer', () {
    const renderer = PdfReportRenderer();

    test('renders Sales Report into valid PDF binary stream', () async {
      final (definition, dataset) = ReferenceReportFixtures.createSalesReport();
      final bytes = await renderer.render(definition, dataset);

      expect(bytes.isNotEmpty, isTrue);

      // Verify PDF magic header: %PDF-
      final headerStr = utf8.decode(bytes.sublist(0, 5));
      expect(headerStr, '%PDF-');

      // Verify EOF marker in trailer
      final trailerStr = utf8.decode(
        bytes.sublist(bytes.length - 30),
        allowMalformed: true,
      );
      expect(trailerStr, contains('%%EOF'));
    });

    test(
      'renders with custom A5 page size and landscape orientation',
      () async {
        const customRenderer = PdfReportRenderer(
          options: PdfReportOptions(
            pageSize: PdfPageSize.a5,
            orientation: PdfOrientation.landscape,
            margin: 20,
          ),
        );

        final (definition, dataset) =
            ReferenceReportFixtures.createSalesReport();
        final bytes = await customRenderer.render(definition, dataset);

        expect(bytes.isNotEmpty, isTrue);
        expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
      },
    );

    test('renders Tax Invoice document with metadata and parameters', () async {
      final (definition, dataset) =
          ReferenceReportFixtures.createInvoiceDocumentReport();
      final bytes = await renderer.render(definition, dataset);

      expect(bytes.isNotEmpty, isTrue);
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('embeds Unicode fonts when rendering an Arabic RTL report', () async {
      final (definition, dataset) =
          ReferenceReportFixtures.createSupplierStatementReport();

      expect(definition.textDirection, DocumentTextDirection.rtl);

      final bytes = await renderer.render(definition, dataset);
      final pdfSource = latin1.decode(bytes, allowInvalid: true);

      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
      expect(pdfSource, contains('/ToUnicode'));
      expect(pdfSource, contains('TraditionalArabic'));
      expect(bytes.length, greaterThan(10000));
    });

    test('embeds bundled Cairo font when fontFamily is cairo', () async {
      final (definition, dataset) =
          ReferenceReportFixtures.createSupplierStatementReport();
      const cairoRenderer = PdfReportRenderer(
        options: PdfReportOptions(fontFamily: 'cairo'),
      );
      final bytes = await cairoRenderer.render(definition, dataset);
      final pdfSource = latin1.decode(bytes, allowInvalid: true);
      expect(pdfSource, contains('Cairo'));
    });

    test('renders multi-page dataset across page boundaries', () async {
      final (baseDef, _) = ReferenceReportFixtures.createSalesReport();
      final manyRows = <DocumentRow>[];

      for (var i = 0; i < 80; i++) {
        manyRows.add(
          DocumentRow(
            index: i,
            cells: {
              'region': DocumentValue.from(
                i < 40 ? 'Region Alpha' : 'Region Beta',
              ),
              'rep': DocumentValue.from('Representative #$i'),
              'ordersCount': DocumentValue.from(i + 1),
              'revenue': DocumentValue.from(
                DecimalNumber.fromInt((i + 1) * 100),
              ),
              'commission': DocumentValue.from(
                DecimalNumber.fromInt((i + 1) * 10),
              ),
            },
          ),
        );
      }

      final schema = DocumentDefinition(
        id: 'multi_page_schema',
        title: 'Large Report',
        columns: baseDef.columns,
      );
      final dataset = DocumentDataset(definition: schema, rows: manyRows);

      final bytes = await renderer.render(baseDef, dataset);
      expect(bytes.length, greaterThan(1000));
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('aborts PDF rendering when cancellation token is cancelled', () async {
      final (definition, dataset) = ReferenceReportFixtures.createSalesReport();
      final token = CancellationToken()..cancel('User cancelled PDF');

      expect(
        () => renderer.render(definition, dataset, cancellationToken: token),
        throwsA(isA<DocumentCancellationFailure>()),
      );
    });

    test(
      'renders compactTable and detailedCards with custom font sizes',
      () async {
        final (definition, dataset) =
            ReferenceReportFixtures.createSalesReport();

        for (final style in ReportLayoutStyle.values) {
          final styledRenderer = PdfReportRenderer(
            options: PdfReportOptions(
              layoutStyle: style,
              titleFontSize: 20,
              headerFontSize: 11,
              bodyFontSize: 10,
              stripedRows: true,
            ),
          );
          final bytes = await styledRenderer.render(definition, dataset);
          expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
          expect(bytes.length, greaterThan(1000));
        }
      },
    );

    test(
      'UnifiedPrintConfig resolves dataset directly or via builder',
      () async {
        final (definition, dataset) =
            ReferenceReportFixtures.createSalesReport();
        final direct = UnifiedPrintConfig(
          title: 'Sales',
          fileNamePrefix: 'sales',
          reportDefinition: definition,
          dataset: dataset,
        );
        expect(await direct.resolveDataset(), same(dataset));

        final lazy = UnifiedPrintConfig(
          title: 'Sales',
          fileNamePrefix: 'sales',
          reportDefinition: definition,
          datasetBuilder: (_) async => dataset,
        );
        expect(await lazy.resolveDataset(), same(dataset));
      },
    );

    test(
      'renders large 2,000-row dataset (>20 pages) via isolate and chunking',
      () async {
        final (baseDef, _) = ReferenceReportFixtures.createSalesReport();
        final manyRows = List<DocumentRow>.generate(
          2000,
          (i) => DocumentRow(
            index: i,
            cells: {
              'region': DocumentValue.from(i < 1000 ? 'North' : 'South'),
              'rep': DocumentValue.from('Rep #$i'),
              'ordersCount': DocumentValue.from(i + 1),
              'revenue': DocumentValue.from(
                DecimalNumber.fromInt((i + 1) * 10),
              ),
              'commission': DocumentValue.from(DecimalNumber.fromInt(i + 1)),
            },
          ),
        );

        final schema = DocumentDefinition(
          id: 'large_dataset_schema',
          title: 'Large 2000-Row Report',
          columns: baseDef.columns,
        );
        final dataset = DocumentDataset(definition: schema, rows: manyRows);

        final bytes = await renderer.render(baseDef, dataset);
        expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
        expect(bytes.length, greaterThan(10000));
      },
    );

    test('renders RTL report with 3-tier grouped column headers', () async {
      final columns = [
        DocumentColumn.text(id: 'sku', label: 'الرمز'),
        DocumentColumn.text(id: 'name', label: 'اسم الصنف'),
        DocumentColumn.integer(
          id: 'exp_main',
          label: 'رئيسي',
          groupLabel: 'الرصيد الدفتري',
        ),
        DocumentColumn.integer(
          id: 'exp_sub',
          label: 'فرعي',
          groupLabel: 'الرصيد الدفتري',
        ),
        DocumentColumn.integer(
          id: 'exp_ana',
          label: 'تحليلي',
          groupLabel: 'الرصيد الدفتري',
        ),
      ];
      final def = ReportDefinition(
        id: 'grouped_test',
        title: 'كشف العجز',
        columns: columns,
        textDirection: DocumentTextDirection.rtl,
      );
      final schema = DocumentDefinition(
        id: 'grouped_test',
        title: 'كشف العجز',
        columns: columns,
      );
      final dataset = DocumentDataset(
        definition: schema,
        rows: [
          DocumentRow(
            index: 0,
            cells: {
              'sku': const TextDocumentValue('SKU-1'),
              'name': const TextDocumentValue('صنف تجريبي'),
              'exp_main': const IntDocumentValue(8),
              'exp_sub': const IntDocumentValue(4),
              'exp_ana': const IntDocumentValue(0),
            },
          ),
        ],
      );
      const gridRenderer = PdfReportRenderer(
        options: PdfReportOptions(stripedRows: true, showGridLines: true),
      );
      final bytes = await gridRenderer.render(def, dataset);
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });
}
