import 'dart:typed_data';

import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:injectable/injectable.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../repositories/wallet_statements_repository.dart';

class ImportWalletFilesParams {
  const ImportWalletFilesParams({
    required this.filesBytes,
    this.fileNames,
    this.groupingOptions = const LedgerGroupingOptions(),
    this.cancellationToken,
    this.onProgress,
  });

  final List<Uint8List> filesBytes;
  final List<String>? fileNames;
  final LedgerGroupingOptions groupingOptions;
  final CancellationToken? cancellationToken;
  final DocumentProgressCallback? onProgress;
}

/// Imports Excel statement files, compares against persisted transactions,
/// skips duplicates, and persists only new transactions & updated accounts.
@injectable
class ImportWalletFilesUseCase
    extends UseCase<ImportWalletFilesParams, WalletImportSummary> {
  const ImportWalletFilesUseCase(this._repository);

  final WalletStatementsRepository _repository;

  @override
  Future<Result<WalletImportSummary>> call(ImportWalletFilesParams param) =>
      runGuarded(
        () => _repository.importExcelFiles(
          filesBytes: param.filesBytes,
          fileNames: param.fileNames,
          groupingOptions: param.groupingOptions,
          cancellationToken: param.cancellationToken,
          onProgress: param.onProgress,
        ),
      );
}
