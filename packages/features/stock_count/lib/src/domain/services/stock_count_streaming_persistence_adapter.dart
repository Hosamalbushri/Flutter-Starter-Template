import 'package:document_engine/document_engine.dart';

import '../entities/stock_count_item.dart';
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

  final List<StockCountItemInput> _staged = [];
  final Set<String> _seenKeys = {};
  bool _inTransaction = false;

  @override
  Future<void> beginTransaction() async {
    _inTransaction = true;
    _staged.clear();
    _seenKeys.clear();
    if (_duplicatePolicy == DuplicatePolicy.skip) {
      final existing = await _repository.listItems(_sessionId);
      for (final item in existing) {
        final sku = item.sku.trim().toLowerCase();
        final bar = item.barcode.trim().toLowerCase();
        if (sku.isNotEmpty) _seenKeys.add('s:$sku');
        if (bar.isNotEmpty) _seenKeys.add('b:$bar');
      }
    }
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
    var accepted = 0;
    for (final row in rows) {
      final input = StockCountImportRowMapper.toItemInput(
        row,
        sessionId: _sessionId,
      );
      if (input == null) continue;

      if (_duplicatePolicy == DuplicatePolicy.skip) {
        final sKey = 's:${input.sku.toLowerCase()}';
        final bKey = 'b:${input.barcode.toLowerCase()}';
        if (_seenKeys.contains(sKey) || _seenKeys.contains(bKey)) {
          continue;
        }
        _seenKeys
          ..add(sKey)
          ..add(bKey);
      }

      _staged.add(input);
      accepted++;
    }
    return accepted;
  }

  @override
  Future<void> commitTransaction() async {
    if (!_inTransaction) {
      throw StateError('Cannot commit without an active transaction');
    }
    try {
      if (_staged.isNotEmpty) {
        await _repository.importItems(
          sessionId: _sessionId,
          items: List<StockCountItemInput>.unmodifiable(_staged),
        );
      }
    } finally {
      _staged.clear();
      _seenKeys.clear();
      _inTransaction = false;
    }
  }

  @override
  Future<void> rollbackTransaction() async {
    _staged.clear();
    _seenKeys.clear();
    _inTransaction = false;
  }
}
