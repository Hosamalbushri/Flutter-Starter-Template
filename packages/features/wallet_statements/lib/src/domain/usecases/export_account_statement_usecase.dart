import 'dart:typed_data';

import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

/// Supported export formats for an extracted [AccountStatement].
enum StatementExportFormat { pdf, xlsx, csv }

/// Input parameters for [ExportAccountStatementUseCase].
class ExportAccountStatementParams {
  const ExportAccountStatementParams({
    required this.statement,
    required this.format,
  });

  final AccountStatement statement;
  final StatementExportFormat format;
}

/// Exports an [AccountStatement] to PDF, XLSX, or CSV bytes.
@injectable
class ExportAccountStatementUseCase
    extends UseCase<ExportAccountStatementParams, Uint8List> {
  const ExportAccountStatementUseCase();

  static const AccountStatementExporter _exporter = AccountStatementExporter();

  @override
  Future<Result<Uint8List>> call(
    ExportAccountStatementParams param,
  ) => runGuarded(() async {
    final bytes = switch (param.format) {
      StatementExportFormat.pdf => await _exporter.toPdfBytes(param.statement),
      StatementExportFormat.xlsx => await _exporter.toXlsxBytes(
        param.statement,
      ),
      StatementExportFormat.csv => await _exporter.toCsvBytes(param.statement),
    };
    return Uint8List.fromList(bytes);
  });
}
