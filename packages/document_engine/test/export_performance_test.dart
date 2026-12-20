import 'dart:convert';
import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:excel_plus/excel_plus.dart';
// Provided transitively via flutter SDK in workspace tests.
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

DocumentDataset _buildBenchmarkDataset(int rowCount) {
  final def = DocumentDefinition(
    id: 'bench_export',
    title: 'Benchmark Export $rowCount',
    columns: const [
      DocumentColumn(id: 'sku', label: 'SKU', type: ColumnType.text),
      DocumentColumn(id: 'barcode', label: 'Barcode', type: ColumnType.text),
      DocumentColumn(id: 'name', label: 'Name', type: ColumnType.text),
      DocumentColumn(id: 'exp_m', label: 'Expected', type: ColumnType.integer),
      DocumentColumn(id: 'cnt_m', label: 'Counted', type: ColumnType.integer),
      DocumentColumn(id: 'var_m', label: 'Variance', type: ColumnType.integer),
    ],
  );
  final rows = List<DocumentRow>.generate(
    rowCount,
    (i) => DocumentRow(
      index: i,
      cells: <String, DocumentValue>{
        'sku': TextDocumentValue('SKU-$i'),
        'barcode': TextDocumentValue('6281000${i.toString().padLeft(6, '0')}'),
        'name': TextDocumentValue('صنف تجريبي رقم $i'),
        'exp_m': IntDocumentValue(10 + (i % 50)),
        'cnt_m': IntDocumentValue(10 + (i % 45)),
        'var_m': IntDocumentValue((i % 45) - (i % 50)),
      },
    ),
    growable: false,
  );
  return DocumentDataset(definition: def, rows: rows);
}

void main() {
  group('Large-scale export performance & validity', () {
    test(
      'exports 50,000 rows to CSV (with BOM), JSON, and valid XLSX fast',
      () async {
        final dataset = _buildBenchmarkDataset(50000);
        const exportDef = ExportDefinition(
          sheetName: 'StockCount',
          protectFormulas: true,
        );

        final csvSw = Stopwatch()..start();
        final csvBytes = await const CsvExportAdapter(
          options: CsvExportOptions(addUtf8Bom: true),
        ).export(dataset, exportDef);
        csvSw.stop();
        expect(csvBytes, isA<Uint8List>());
        expect(csvBytes.sublist(0, 3), equals(const [0xEF, 0xBB, 0xBF]));
        expect(csvSw.elapsedMilliseconds, lessThan(10000));

        final jsonSw = Stopwatch()..start();
        final jsonBytes = await const JsonExportAdapter().export(
          dataset,
          exportDef,
        );
        jsonSw.stop();
        final decodedJson = jsonDecode(utf8.decode(jsonBytes)) as List<dynamic>;
        expect(decodedJson, hasLength(50000));
        expect(jsonSw.elapsedMilliseconds, lessThan(10000));

        final xlsxSw = Stopwatch()..start();
        final xlsxBytes = await const XlsxExportAdapter(
          options: XlsxExportOptions(isRtl: true),
        ).export(dataset, exportDef);
        xlsxSw.stop();
        expect(xlsxBytes.length, greaterThan(100000));
        expect(xlsxSw.elapsedMilliseconds, lessThan(20000));

        // Verify OOXML round-trip compatibility via excel_plus parser
        final parsedExcel = Excel.decodeBytes(xlsxBytes);
        expect(parsedExcel.tables.containsKey('StockCount'), isTrue);
        final sheet = parsedExcel.tables['StockCount']!;
        expect(sheet.maxRows, 50001); // header + 50,000 rows
        expect(sheet.row(1)[0]?.value.toString(), 'SKU-0');
      },
    );
  });
}
