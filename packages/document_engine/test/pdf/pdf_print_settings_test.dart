import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:test/test.dart';

void main() {
  group('PdfPrintSettings', () {
    test('serializes and deserializes header, footer, and font family', () {
      const settings = PdfPrintSettings(
        headerRightText: 'شركة النخبة',
        headerCenterText: 'تقرير المبيعات',
        headerLeftText: 'الفرع الرئيسي',
        footerText: 'شكراً لتعاملكم معنا',
        fontFamily: 'cairo',
      );

      final roundTrip = PdfPrintSettings.fromJson(settings.toJson());
      expect(roundTrip, settings);
      expect(roundTrip.hasHeaderColumns, isTrue);
    });

    test('renders PDF bytes with custom 3-column header and footer', () async {
      const settings = PdfPrintSettings(
        headerRightText: 'Right Col',
        headerCenterText: 'Center Col',
        headerLeftText: 'Left Col',
        footerText: 'Custom Footer Note',
        fontFamily: 'cairo',
      );

      final options = const PdfReportOptions().applyPrintSettings(settings);
      expect(options.headerRightText, 'Right Col');
      expect(options.headerCenterText, 'Center Col');
      expect(options.headerLeftText, 'Left Col');
      expect(options.footerText, 'Custom Footer Note');
      expect(options.fontFamily, 'cairo');

      final (definition, dataset) = ReferenceReportFixtures.createSalesReport();

      final bytes = await PdfReportRenderer(
        options: options,
      ).render(definition, dataset);
      final header = String.fromCharCodes(Uint8List.fromList(bytes).take(5));
      expect(header, '%PDF-');
      expect(bytes.length, greaterThan(500));
    });
  });
}
