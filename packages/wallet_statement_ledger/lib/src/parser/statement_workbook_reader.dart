import 'dart:typed_data';

import 'package:document_engine/document_engine.dart';
import 'package:excel_plus/excel_plus.dart';

import '../models/statement_metadata.dart';
import '../models/wallet_transaction.dart';
import '../normalizer/account_normalizer.dart';

/// Result of reading a single statement Excel file.
class StatementWorkbookResult {
  const StatementWorkbookResult({
    required this.metadata,
    required this.transactions,
  });

  final StatementFileMetadata metadata;
  final List<RawWalletTransaction> transactions;
}

/// Reads mobile wallet statement Excel (`.xlsx`) files where top rows contain
/// merged customer/period metadata followed by the 8-column transaction table.
class StatementWorkbookReader {
  const StatementWorkbookReader({this.sheetName});

  /// Optional sheet name override. If `null`, uses `'Transactions'` if present,
  /// otherwise the first sheet in the workbook.
  final String? sheetName;

  static final RegExp _timestampRe = RegExp(
    r'^(\d{1,2})/(\d{1,2})/(\d{4})\s*\((\d{1,2}):(\d{2})\)$',
  );
  static final RegExp _customerRe = RegExp(r'اسم العميل:\s*(.+)$');
  static final RegExp _periodAndAccountRe = RegExp(
    r'(\d{2}-\d{2}-\d{4})\s*-\s*(\d{2}-\d{2}-\d{4}).*?رقم الحساب:\s*(\d+)',
  );

  /// Decodes an `.xlsx` byte buffer and extracts metadata + raw transactions.
  StatementWorkbookResult readBytes(Uint8List bytes) {
    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (e) {
      throw DocumentParseFailure('Failed to decode Excel workbook: $e');
    }

    if (excel.tables.isEmpty) {
      throw const DocumentParseFailure('Excel workbook contains no sheets.');
    }

    final resolvedSheetName = _resolveSheetName(excel);
    final sheet = excel.tables[resolvedSheetName];
    if (sheet == null || sheet.rows.isEmpty) {
      throw DocumentParseFailure(
        'Sheet "$resolvedSheetName" is empty or missing.',
      );
    }

    final rawRows = sheet.rows
        .map((row) => row.map((cell) => _unwrapCellValue(cell?.value)).toList())
        .toList();

    return readRows(rawRows, sheetName: resolvedSheetName);
  }

  /// Parses raw 2D row values (useful for testing or pre-decoded sheets).
  StatementWorkbookResult readRows(
    List<List<Object?>> rows, {
    String sheetName = 'Transactions',
  }) {
    if (rows.isEmpty) {
      throw const DocumentParseFailure('Statement sheet contains no rows.');
    }

    final headerInfo = _findHeaderRow(rows);
    if (headerInfo == null) {
      throw const DocumentParseFailure(
        'Could not locate transaction table header row '
        '(expected columns: مدين, دائن, العملة, التاريخ, العملية, الرصيد, الرقم المرجعي, البيان).',
      );
    }

    final (headerIndex, colMap) = headerInfo;
    final metadata = _extractMetadata(
      rows.sublist(0, headerIndex),
      sheetName: sheetName,
    );

    final transactions = <RawWalletTransaction>[];
    for (var i = headerIndex + 1; i < rows.length; i++) {
      final row = rows[i];
      if (_isRowEmpty(row)) continue;

      final ref = _cellString(row, colMap['reference']!);
      final op = _cellString(row, colMap['operation']!);
      final desc = _cellString(row, colMap['description']!);
      final currency = AccountNormalizer.normalizeCurrency(
        _cellString(row, colMap['currency']!),
      );

      // Skip trailing summary/empty rows that lack a reference or operation.
      if (ref.isEmpty && op.isEmpty) continue;

      final timestamp = _parseTimestamp(_cellValue(row, colMap['date']!));
      final debit = _parseNumber(
        _cellValue(row, colMap['debit']!),
        allowNegative: false,
      );
      final credit = _parseNumber(
        _cellValue(row, colMap['credit']!),
        allowNegative: false,
      );
      final balance = _parseNumber(_cellValue(row, colMap['balance']!));

      transactions.add(
        RawWalletTransaction(
          debit: debit,
          credit: credit,
          currency: currency,
          timestamp: timestamp,
          operationRaw: op,
          walletBalanceAfter: balance,
          referenceNumber: ref,
          descriptionRaw: desc,
          sourceRowNumber: i + 1,
        ),
      );
    }

    return StatementWorkbookResult(
      metadata: metadata,
      transactions: transactions,
    );
  }

  String _resolveSheetName(Excel excel) {
    if (sheetName != null) {
      if (!excel.tables.containsKey(sheetName)) {
        throw DocumentParseFailure('Sheet "$sheetName" not found in workbook.');
      }
      return sheetName!;
    }
    if (excel.tables.containsKey('Transactions')) {
      return 'Transactions';
    }
    return excel.tables.keys.first;
  }

  (int, Map<String, int>)? _findHeaderRow(List<List<Object?>> rows) {
    final limit = rows.length < 15 ? rows.length : 15;
    for (var r = 0; r < limit; r++) {
      final row = rows[r];
      final map = <String, int>{};
      for (var c = 0; c < row.length; c++) {
        final label = (row[c]?.toString() ?? '').trim();
        switch (label) {
          case 'مدين':
            map['debit'] = c;
          case 'دائن':
            map['credit'] = c;
          case 'العملة':
            map['currency'] = c;
          case 'التاريخ':
            map['date'] = c;
          case 'العملية':
            map['operation'] = c;
          case 'الرصيد':
            map['balance'] = c;
          case 'الرقم المرجعي':
            map['reference'] = c;
          case 'البيان':
            map['description'] = c;
        }
      }
      if (map.length == 8) {
        return (r, map);
      }
    }
    return null;
  }

  StatementFileMetadata _extractMetadata(
    List<List<Object?>> topRows, {
    required String sheetName,
  }) {
    String? customerName;
    String? accountNumber;
    DateTime? fromDate;
    DateTime? toDate;
    final rawLines = <String>[];

    for (final row in topRows) {
      final nonEmpty = row
          .map((e) => e?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (nonEmpty.isEmpty) continue;
      final line = nonEmpty.first;
      rawLines.add(line);

      final custMatch = _customerRe.firstMatch(line);
      if (custMatch != null) {
        customerName = custMatch.group(1)?.trim();
      }

      final periodMatch = _periodAndAccountRe.firstMatch(line);
      if (periodMatch != null) {
        fromDate = _parseDashDate(periodMatch.group(1)!);
        toDate = _parseDashDate(periodMatch.group(2)!);
        accountNumber = periodMatch.group(3)?.trim();
      }
    }

    return StatementFileMetadata(
      customerName: customerName,
      accountNumber: accountNumber,
      fromDate: fromDate,
      toDate: toDate,
      sheetName: sheetName,
      rawHeaderLines: rawLines,
    );
  }

  DateTime? _parseDashDate(String ddMmYyyy) {
    final parts = ddMmYyyy.split('-');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  DateTime _parseTimestamp(Object? value) {
    if (value is DateTime) return value;
    final text = (value?.toString() ?? '').trim();
    final match = _timestampRe.firstMatch(text);
    if (match != null) {
      return DateTime(
        int.parse(match.group(3)!),
        int.parse(match.group(2)!),
        int.parse(match.group(1)!),
        int.parse(match.group(4)!),
        int.parse(match.group(5)!),
      );
    }
    final iso = DateTime.tryParse(text);
    if (iso != null) return iso;
    throw DocumentParseFailure('Invalid transaction timestamp: "$text"');
  }

  double _parseNumber(Object? value, {bool allowNegative = true}) {
    if (value == null) return 0;
    final double parsed;
    if (value is num) {
      parsed = value.toDouble();
    } else {
      final cleaned = AccountNormalizer.normalizeDigits(
        value.toString(),
      ).replaceAll(',', '').replaceAll('٬', '').replaceAll('\u00A0', '').trim();
      if (cleaned.isEmpty) return 0;
      parsed =
          double.tryParse(cleaned) ??
          (throw DocumentParseFailure('Invalid numeric cell value: "$value"'));
    }
    if (!parsed.isFinite) {
      throw DocumentParseFailure('Non-finite numeric cell value: "$value"');
    }
    if (!allowNegative && parsed < 0) {
      throw DocumentParseFailure(
        'Negative debit/credit value not allowed: "$value"',
      );
    }
    return parsed;
  }

  Object? _cellValue(List<Object?> row, int colIndex) =>
      colIndex < row.length ? row[colIndex] : null;

  String _cellString(List<Object?> row, int colIndex) =>
      (_cellValue(row, colIndex)?.toString() ?? '').trim();

  bool _isRowEmpty(List<Object?> row) =>
      row.every((cell) => cell == null || cell.toString().trim().isEmpty);

  Object? _unwrapCellValue(CellValue? value) {
    return switch (value) {
      null => null,
      TextCellValue(:final value) => value.text ?? '',
      IntCellValue(:final value) => value,
      DoubleCellValue(:final value) => value,
      BoolCellValue(:final value) => value,
      DateCellValue(:final year, :final month, :final day) => DateTime(
        year,
        month,
        day,
      ),
      DateTimeCellValue(
        :final year,
        :final month,
        :final day,
        :final hour,
        :final minute,
        :final second,
      ) =>
        DateTime(year, month, day, hour, minute, second),
      _ => value.toString(),
    };
  }
}
