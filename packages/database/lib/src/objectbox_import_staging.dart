import '../objectbox.g.dart';
import 'atomic_write_coordinator.dart';
import 'entities/import_staged_row_entity.dart';

/// ObjectBox-backed write-ahead staging for one import job.
///
/// Input rows are committed to an invisible staging box in bounded batches.
/// [commit] replays them inside one ObjectBox write transaction and deletes
/// them in that same transaction. A process crash therefore leaves either the
/// original feature data plus replayable staging, or the complete new dataset.
class ObjectBoxImportStaging {
  ObjectBoxImportStaging({
    required Store store,
    required AtomicWriteCoordinator atomic,
    required this.jobId,
  }) : _atomic = atomic,
       _box = store.box<ImportStagedRowEntity>();

  final AtomicWriteCoordinator _atomic;
  final Box<ImportStagedRowEntity> _box;
  final String jobId;
  int _nextSequence = 0;

  Future<int> saveJsonRows(List<String> rows) async {
    final entities = [
      for (final row in rows)
        ImportStagedRowEntity(
          jobId: jobId,
          sequence: _nextSequence++,
          rowJson: row,
        ),
    ];
    await _atomic.run(() async {
      _atomic.stage(
        sync: () => _box.putMany(entities),
        async: () async => _box.putMany(entities),
      );
    });
    return entities.length;
  }

  Future<void> commit(void Function(String rowJson) applyRow) async {
    await _atomic.run(() async {
      _atomic.stage(
        sync: () => _applyAndClear(applyRow),
        async: () async => _applyAndClear(applyRow),
      );
    });
  }

  Future<void> rollback() async {
    await _atomic.run(() async {
      _atomic.stage(
        sync: _clear,
        async: () async => _clear(),
      );
    });
  }

  void _applyAndClear(void Function(String rowJson) applyRow) {
    final query =
        _box
            .query(ImportStagedRowEntity_.jobId.equals(jobId))
            .order(ImportStagedRowEntity_.sequence)
            .build()
          ..limit = 256;
    try {
      while (true) {
        final batch = query.find();
        if (batch.isEmpty) break;
        for (final staged in batch) {
          applyRow(staged.rowJson);
        }
        _box.removeMany(batch.map((row) => row.id).toList(growable: false));
      }
    } finally {
      query.close();
    }
  }

  void _clear() {
    final query = _box
        .query(ImportStagedRowEntity_.jobId.equals(jobId))
        .build();
    try {
      query.remove();
    } finally {
      query.close();
    }
  }
}
