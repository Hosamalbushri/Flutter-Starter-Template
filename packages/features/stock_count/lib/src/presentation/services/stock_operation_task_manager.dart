import 'dart:async';

import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_merge_compare.dart';
import '../../domain/usecases/compare_stock_sessions.dart';
import '../../domain/usecases/create_session_from_comparison.dart';
import '../../domain/usecases/merge_stock_sessions.dart';

/// Snapshot of a background stock-count merge operation.
class StockMergeTask {
  StockMergeTask({
    required this.taskKey,
    required this.title,
    this.isRunning = true,
    this.progress,
    this.result,
    this.errorMessage,
  });

  final String taskKey;
  final String title;
  bool isRunning;
  StockOperationProgress? progress;
  StockCountMergeResult? result;
  String? errorMessage;
}

/// Snapshot of a background stock-count comparison operation.
class StockComparisonTask {
  StockComparisonTask({
    required this.taskKey,
    required this.sessionIdA,
    required this.sessionIdB,
    this.isRunning = true,
    this.progress,
    this.report,
    this.errorMessage,
  });

  final String taskKey;
  final String sessionIdA;
  final String sessionIdB;
  bool isRunning;
  StockOperationProgress? progress;
  StockComparisonReport? report;
  String? errorMessage;
}

/// Snapshot of a background save-session-from-comparison operation.
class StockSaveSessionTask {
  StockSaveSessionTask({
    required this.taskKey,
    required this.title,
    this.isRunning = true,
    this.progress,
    this.session,
    this.errorMessage,
  });

  final String taskKey;
  final String title;
  bool isRunning;
  StockOperationProgress? progress;
  StockCountSession? session;
  String? errorMessage;
}

/// Singleton manager that keeps stock merge, comparison, and save-as-session
/// operations running in the background across route navigation so users can
/// leave, track live progress, and return to the finished result.
class StockOperationTaskManager extends ChangeNotifier {
  StockOperationTaskManager._();

  static final StockOperationTaskManager instance =
      StockOperationTaskManager._();

  final Map<String, StockMergeTask> _mergeTasks = <String, StockMergeTask>{};
  final Map<String, StockComparisonTask> _compareTasks =
      <String, StockComparisonTask>{};
  final Map<String, StockSaveSessionTask> _saveTasks =
      <String, StockSaveSessionTask>{};
  final Map<String, Future<Result<StockCountMergeResult>>> _mergeFutures =
      <String, Future<Result<StockCountMergeResult>>>{};
  final Map<String, Future<Result<StockComparisonReport>>> _compareFutures =
      <String, Future<Result<StockComparisonReport>>>{};
  final Map<String, Future<Result<StockCountSession>>> _saveFutures =
      <String, Future<Result<StockCountSession>>>{};

  bool _notifyScheduled = false;

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  static String compareKey(String sessionIdA, String sessionIdB) =>
      'compare_${sessionIdA}_$sessionIdB';

  List<StockMergeTask> get mergeTasks =>
      List<StockMergeTask>.unmodifiable(_mergeTasks.values);

  List<StockComparisonTask> get comparisonTasks =>
      List<StockComparisonTask>.unmodifiable(_compareTasks.values);

  List<StockSaveSessionTask> get saveSessionTasks =>
      List<StockSaveSessionTask>.unmodifiable(_saveTasks.values);

  StockMergeTask? mergeTaskFor(String key) => _mergeTasks[key];

  StockSaveSessionTask? saveTaskFor(String key) => _saveTasks[key];

  StockComparisonTask? comparisonTaskFor(
    String sessionIdA,
    String sessionIdB,
  ) => _compareTasks[compareKey(sessionIdA, sessionIdB)];

  bool get hasRunningMerge => _mergeTasks.values.any((t) => t.isRunning);

  /// Starts a background merge operation that survives screen disposal.
  ({String taskKey, Future<Result<StockCountMergeResult>> future}) startMerge({
    required MergeStockSessionsUseCase useCase,
    required List<String> sessionIds,
    required String title,
    required String warehouseName,
  }) {
    final key = 'merge_${DateTime.now().microsecondsSinceEpoch}';
    final task = StockMergeTask(
      taskKey: key,
      title: title,
      progress: const StockOperationProgress(
        phase: StockOperationPhase.reading,
      ),
    );
    _mergeTasks[key] = task;
    _scheduleNotify();

    final future = _runMerge(
      key: key,
      task: task,
      useCase: useCase,
      sessionIds: sessionIds,
      title: title,
      warehouseName: warehouseName,
    );
    _mergeFutures[key] = future;
    unawaited(future);
    return (taskKey: key, future: future);
  }

  Future<Result<StockCountMergeResult>> _runMerge({
    required String key,
    required StockMergeTask task,
    required MergeStockSessionsUseCase useCase,
    required List<String> sessionIds,
    required String title,
    required String warehouseName,
  }) async {
    final res = await useCase(
      MergeStockSessionsParams(
        sessionIds: sessionIds,
        title: title,
        warehouseName: warehouseName,
        onProgress: (progress) {
          task.progress = progress;
          _scheduleNotify();
        },
      ),
    );
    task.isRunning = false;
    switch (res) {
      case Ok(:final value):
        task.result = value;
      case Err(:final failure):
        task.errorMessage = failure.message;
    }
    _mergeFutures.remove(key)?.ignore();
    _scheduleNotify();
    return res;
  }

  /// Starts a background comparison or attaches to an existing running or
  /// completed comparison for ([sessionIdA], [sessionIdB]).
  ({
    StockComparisonTask task,
    Future<Result<StockComparisonReport>>? inFlightFuture,
  })
  startOrAttachComparison({
    required String sessionIdA,
    required String sessionIdB,
    required CompareStockSessionsUseCase useCase,
    bool forceRefresh = false,
  }) {
    final key = compareKey(sessionIdA, sessionIdB);
    final existing = _compareTasks[key];
    if (!forceRefresh && existing != null) {
      if (existing.isRunning) {
        return (task: existing, inFlightFuture: _compareFutures[key]);
      }
      if (existing.report != null) {
        return (task: existing, inFlightFuture: null);
      }
    }

    final task = StockComparisonTask(
      taskKey: key,
      sessionIdA: sessionIdA,
      sessionIdB: sessionIdB,
      progress: const StockOperationProgress(
        phase: StockOperationPhase.reading,
      ),
    );
    _compareTasks[key] = task;
    _scheduleNotify();

    final future = _runComparison(
      key: key,
      task: task,
      useCase: useCase,
    );
    _compareFutures[key] = future;
    unawaited(future);
    return (task: task, inFlightFuture: future);
  }

  Future<Result<StockComparisonReport>> _runComparison({
    required String key,
    required StockComparisonTask task,
    required CompareStockSessionsUseCase useCase,
  }) async {
    final res = await useCase(
      CompareStockSessionsParams(
        sessionIdA: task.sessionIdA,
        sessionIdB: task.sessionIdB,
        onProgress: (progress) {
          task.progress = progress;
          _scheduleNotify();
        },
      ),
    );
    task.isRunning = false;
    switch (res) {
      case Ok(:final value):
        task.report = value;
      case Err(:final failure):
        task.errorMessage = failure.message;
    }
    _compareFutures.remove(key)?.ignore();
    _scheduleNotify();
    return res;
  }

  /// Starts a background save-as-session operation from a resolved comparison.
  ({String taskKey, Future<Result<StockCountSession>> future})
  startCreateSessionFromComparison({
    required CreateSessionFromComparisonUseCase useCase,
    required StockComparisonReport report,
    required String title,
    required String warehouseName,
  }) {
    final key = 'save_cmp_${DateTime.now().microsecondsSinceEpoch}';
    final task = StockSaveSessionTask(
      taskKey: key,
      title: title,
      progress: StockOperationProgress(
        phase: StockOperationPhase.processing,
        processed: 0,
        total: report.rows.length,
      ),
    );
    _saveTasks[key] = task;
    _scheduleNotify();

    final future = _runSaveSession(
      key: key,
      task: task,
      useCase: useCase,
      report: report,
      title: title,
      warehouseName: warehouseName,
    );
    _saveFutures[key] = future;
    unawaited(future);
    return (taskKey: key, future: future);
  }

  Future<Result<StockCountSession>> _runSaveSession({
    required String key,
    required StockSaveSessionTask task,
    required CreateSessionFromComparisonUseCase useCase,
    required StockComparisonReport report,
    required String title,
    required String warehouseName,
  }) async {
    final res = await useCase(
      CreateSessionFromComparisonParams(
        report: report,
        title: title,
        warehouseName: warehouseName,
        onProgress: (progress) {
          task.progress = progress;
          _scheduleNotify();
        },
      ),
    );
    task.isRunning = false;
    switch (res) {
      case Ok(:final value):
        task.session = value;
      case Err(:final failure):
        task.errorMessage = failure.message;
    }
    _saveFutures.remove(key)?.ignore();
    _scheduleNotify();
    return res;
  }

  void clearMergeTask(String key) {
    if (_mergeTasks.remove(key) != null) {
      _scheduleNotify();
    }
  }

  void clearComparisonTask(String key) {
    if (_compareTasks.remove(key) != null) {
      _scheduleNotify();
    }
  }

  void clearSaveTask(String key) {
    if (_saveTasks.remove(key) != null) {
      _scheduleNotify();
    }
  }

  @visibleForTesting
  void clearAll() {
    _mergeTasks.clear();
    _compareTasks.clear();
    _saveTasks.clear();
    _mergeFutures.clear();
    _compareFutures.clear();
    _saveFutures.clear();
    _scheduleNotify();
  }
}
