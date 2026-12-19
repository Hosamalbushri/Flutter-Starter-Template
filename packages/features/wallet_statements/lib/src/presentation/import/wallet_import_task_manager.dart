import 'package:architecture/architecture.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../../domain/repositories/wallet_statements_repository.dart';
import '../../domain/usecases/import_wallet_files_usecase.dart';

/// Immutable snapshot of a background wallet Excel import task.
@immutable
class WalletImportTaskState {
  const WalletImportTaskState({
    required this.isRunning,
    required this.fileNames,
    required this.cancellationToken,
    this.progress,
    this.summary,
    this.errorMessage,
    this.wasCancelled = false,
  });

  final bool isRunning;
  final List<String> fileNames;
  final CancellationToken cancellationToken;
  final DocumentProgress? progress;
  final WalletImportSummary? summary;
  final String? errorMessage;
  final bool wasCancelled;

  WalletImportTaskState copyWith({
    bool? isRunning,
    DocumentProgress? progress,
    WalletImportSummary? summary,
    String? errorMessage,
    bool? wasCancelled,
    bool clearError = false,
  }) {
    return WalletImportTaskState(
      isRunning: isRunning ?? this.isRunning,
      fileNames: fileNames,
      cancellationToken: cancellationToken,
      progress: progress ?? this.progress,
      summary: summary ?? this.summary,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      wasCancelled: wasCancelled ?? this.wasCancelled,
    );
  }
}

/// Coordinates background-capable wallet statement imports independently of
/// widget lifecycles, matching `UnifiedImportTaskManager` in `shared_ui`.
class WalletImportTaskManager extends ChangeNotifier {
  WalletImportTaskManager._();

  static final WalletImportTaskManager instance = WalletImportTaskManager._();

  WalletImportTaskState? _task;

  WalletImportTaskState? get currentTask => _task;

  Future<void> startImport({
    required ImportWalletFilesUseCase useCase,
    required List<Uint8List> filesBytes,
    required List<String> fileNames,
    LedgerGroupingOptions groupingOptions = const LedgerGroupingOptions(),
    VoidCallback? onCompleted,
  }) async {
    if (filesBytes.isEmpty) return;

    _task?.cancellationToken.cancel();
    final token = CancellationToken();
    _task = WalletImportTaskState(
      isRunning: true,
      fileNames: List<String>.unmodifiable(fileNames),
      cancellationToken: token,
      progress: DocumentProgress(
        phase: DocumentPhase.reading,
        current: 0,
        total: filesBytes.length,
      ),
    );
    notifyListeners();

    final result = await useCase(
      ImportWalletFilesParams(
        filesBytes: filesBytes,
        fileNames: fileNames,
        groupingOptions: groupingOptions,
        cancellationToken: token,
        onProgress: (progress) {
          final current = _task;
          if (current == null || !identical(current.cancellationToken, token)) {
            return;
          }
          _task = current.copyWith(progress: progress);
          notifyListeners();
        },
      ),
    );

    final current = _task;
    if (current == null || !identical(current.cancellationToken, token)) {
      return;
    }

    switch (result) {
      case Ok(:final value):
        _task = current.copyWith(
          isRunning: false,
          summary: value,
          clearError: true,
        );
        notifyListeners();
        onCompleted?.call();
      case Err(:final failure):
        if (token.isCancelled) {
          _task = current.copyWith(
            isRunning: false,
            wasCancelled: true,
            clearError: true,
          );
        } else {
          _task = current.copyWith(
            isRunning: false,
            errorMessage: failure.message,
          );
        }
        notifyListeners();
    }
  }

  void cancel() {
    final current = _task;
    if (current == null || !current.isRunning) return;
    current.cancellationToken.cancel();
  }

  void clear() {
    if (_task == null) return;
    if (_task!.isRunning) return;
    _task = null;
    notifyListeners();
  }
}
