import 'package:meta/meta.dart';

/// Metadata extracted from the top header rows of a wallet statement Excel file.
@immutable
class StatementFileMetadata {
  const StatementFileMetadata({
    this.customerName,
    this.accountNumber,
    this.fromDate,
    this.toDate,
    this.sheetName = 'Transactions',
    this.rawHeaderLines = const [],
  });

  /// Wallet owner name from row 1 (e.g., `حسام حازم علي مصلح البشاري`).
  final String? customerName;

  /// Wallet account number from row 2 (e.g., `773939279`).
  final String? accountNumber;

  /// Statement period start date, if parsed from row 2.
  final DateTime? fromDate;

  /// Statement period end date, if parsed from row 2.
  final DateTime? toDate;

  /// Source worksheet name.
  final String sheetName;

  /// Unparsed raw top header lines preserved for auditability.
  final List<String> rawHeaderLines;
}
