import 'dart:convert';
import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:test/test.dart';

void main() {
  group('PdfPrintSettings & DocumentEngineSettings', () {
    test('serializes and deserializes header, footer, and font family', () {
      const settings = PdfPrintSettings(
        headerRightText: 'شركة النخبة',
        headerCenterText: 'تقرير المبيعات',
        headerLeftText: 'الفرع الرئيسي',
        footerText: 'شكراً لتعاملكم معنا',
        fontFamily: 'helvetica',
      );

      final roundTrip = PdfPrintSettings.fromJson(settings.toJson());
      expect(roundTrip, settings);
      expect(roundTrip.hasHeaderColumns, isTrue);
    });

    test(
      'DocumentEngineSettings round-trips all 23 options and builds adapters',
      () async {
        const settings = DocumentEngineSettings(
          headerRightText: 'Right',
          headerCenterText: 'Center',
          headerLeftText: 'Left',
          footerText: 'Footer',
          fontFamily: 'courier',
          titleFontSize: 20,
          bodyFontSize: 11,
          pageSize: PdfPageSize.letter,
          orientation: PdfOrientation.landscape,
          layoutStyle: ReportLayoutStyle.compactTable,
          margin: 24,
          stripedRows: true,
          csvFieldDelimiter: ';',
          csvAddUtf8Bom: true,
          xlsxDefaultSheetName: 'CustomSheet',
          jsonPrettyPrint: false,
          thermalPaperWidth: ThermalPaperWidth.mm58,
        );

        final decoded = DocumentEngineSettings.fromJson(settings.toJson());
        expect(decoded, settings);

        final pdfOptions = decoded.applyToPdfOptions(const PdfReportOptions());
        expect(pdfOptions.fontFamily, 'courier');
        expect(pdfOptions.pageSize, PdfPageSize.letter);
        expect(pdfOptions.orientation, PdfOrientation.landscape);
        expect(pdfOptions.layoutStyle, ReportLayoutStyle.compactTable);
        expect(pdfOptions.stripedRows, isTrue);

        final (_, dataset) = ReferenceReportFixtures.createSalesReport();
        final registry = DocumentFormatRegistry.withSettings(decoded);
        final csvBytes = await registry
            .getExportAdapter('csv')
            .export(dataset, const ExportDefinition());
        final csvText = utf8.decode(csvBytes);
        expect(csvText.contains(';'), isTrue);

        final jsonBytes = await registry
            .getExportAdapter('json')
            .export(dataset, const ExportDefinition());
        final jsonText = utf8.decode(jsonBytes);
        expect(jsonText.contains('\n'), isFalse);
      },
    );

    test(
      'renders PDF bytes with custom 3-column header, logo, repeat toggle, and font',
      () async {
        // 1x1 transparent PNG.
        const sampleLogoBase64 =
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
        const settings = DocumentEngineSettings(
          headerRightText: 'Line 1\nLine 2',
          headerCenterLogoBase64: sampleLogoBase64,
          headerLeftText: 'Branch A\nBranch B',
          footerText: 'Custom Footer Note',
          repeatHeaderOnAllPages: false,
          fontFamily: 'helvetica',
        );

        final options = settings.applyToPdfOptions(const PdfReportOptions());
        expect(options.repeatHeaderOnAllPages, isFalse);
        expect(options.headerCenterLogoBase64, sampleLogoBase64);

        final (definition, dataset) =
            ReferenceReportFixtures.createSalesReport();

        final bytes = await PdfReportRenderer(
          options: options,
        ).render(definition, dataset);
        final header = String.fromCharCodes(Uint8List.fromList(bytes).take(5));
        expect(header, '%PDF-');
        expect(bytes.length, greaterThan(500));
      },
    );
  });
}
