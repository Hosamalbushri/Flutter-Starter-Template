import 'package:document_engine/document_engine.dart';

import '../entities/stock_count_item.dart';
import '../entities/stock_count_settings.dart';
import '../repositories/stock_count_repository.dart';
import 'stock_count_import_row_mapper.dart';

/// Transactional [ImportPersistenceAdapter] that stages validated
/// [DocumentRow] chunks and commits them into a stock count session.
class StockCountStreamingPersistenceAdapter
    implements ImportPersistenceAdapter {
  StockCountStreamingPersistenceAdapter({
    required StockCountRepository repository,
    required String sessionId,
    required DuplicatePolicy duplicatePolicy,
    // Private fields cannot use initializing formals with named parameters.
    // ignore: prefer_initializing_formals
  }) : _repository = repository,
       // Private fields cannot use initializing formals with named parameters.
       // ignore: prefer_initializing_formals
       _sessionId = sessionId,
       // Private fields cannot use initializing formals with named parameters.
       // ignore: prefer_initializing_formals
       _duplicatePolicy = duplicatePolicy;

  final StockCountRepository _repository;
  final String _sessionId;
  final DuplicatePolicy _duplicatePolicy;

  static const int _flushBatchSize = 2500;

  final List<StockCountItemInput> _staged = [];
  bool _inTransaction = false;

  @override
  Future<void> beginTransaction() async {
    _inTransaction = true;
    _staged.clear();
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    if (!_inTransaction) {
      throw StateError('Cannot save chunk outside an active transaction');
    }
    final settings = StockCountSettings.current;
    var accepted = 0;
    for (final row in rows) {
      final input = StockCountImportRowMapper.toItemInput(
        row,
        sessionId: _sessionId,
      );
      if (input == null) continue;
      final expTotal =
          (input.expectedMainQty *
              input.subUnitFactor *
              input.analyticalUnitFactor) +
          (input.expectedSubQty * input.analyticalUnitFactor) +
          input.expectedAnalyticalQty;
      if (!settings.allowZeroExpectedItems && expTotal == 0) {
        accepted++;
        continue;
      }
      if (!settings.allowNegativeExpectedItems && expTotal < 0) {
        accepted++;
        continue;
      }

      _staged.add(input);
      accepted++;
      if (_staged.length >= _flushBatchSize) {
        await _flushStaged();
      }
    }
    return accepted;
  }

  Future<void> _flushStaged() async {
    if (_staged.isEmpty) return;
    final batch = List<StockCountItemInput>.unmodifiable(_staged);
    _staged.clear();
    if (_duplicatePolicy == DuplicatePolicy.skip) {
      // StreamingWorker already deduplicates within the file via Compact64HashSet;
      // repository importItems merges/persists the chunk atomically.
    }
    await _repository.importItems(sessionId: _sessionId, items: batch);
  }

  @override
  Future<void> commitTransaction() async {
    if (!_inTransaction) {
      throw StateError('Cannot commit without an active transaction');
    }
    try {
      await _flushStaged();
    } finally {
      _staged.clear();
      _inTransaction = false;
    }
  }

  @override
  Future<void> rollbackTransaction() async {
    _staged.clear();
    _inTransaction = false;
  }
}
