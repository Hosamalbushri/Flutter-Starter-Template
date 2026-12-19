// CLI benchmark tool prints worker timings directly to stdout.
// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io';

import 'package:document_engine/document_engine.dart';

void main() async {
  final tempDir = await Directory.systemTemp.createTemp('worker_benchmark_');
  final csvFile = File('${tempDir.path}/bench-100k.csv');
  print('Generating 100,000-row CSV...');
  final genWatch = Stopwatch()..start();
  final sink = csvFile.openWrite()..writeln('id,title,url');
  for (var i = 0; i < 100000; i++) {
    sink.writeln('$i,${i.isEven ? "عنصر" : "Item"} $i,https://example.com/$i');
    if (i % 10000 == 0) await sink.flush();
  }
  await sink.close();
  genWatch.stop();
  print('Generated in ${genWatch.elapsedMilliseconds} ms');

  final definition = ImportDefinition(
    targetDefinition: DocumentDefinition(
      id: 'bookmarks',
      title: 'Bookmarks',
      columns: [
        DocumentColumn.integer(
          id: 'id',
          label: 'ID',
          isRequired: true,
          isUnique: true,
        ),
        DocumentColumn.text(id: 'title', label: 'Title', isRequired: true),
        DocumentColumn.text(
          id: 'url',
          label: 'URL',
          isRequired: true,
          isUnique: true,
        ),
      ],
    ),
    maxRows: 100000,
  );

  // Test different batch sizes: 100, 250, 500, 1000
  for (final batchSize in [100, 250, 500, 1000]) {
    final persistence = _CountingPersistence();
    final sw = Stopwatch()..start();
    final result = await StreamingImportWorker.execute(
      filePath: csvFile.path,
      format: 'csv',
      definition: definition,
      persistence: persistence,
      options: StreamingImportOptions(
        persistenceBatchSize: batchSize,
      ),
    );
    sw.stop();
    print(
      'BATCH SIZE $batchSize: total=${result.totalRows}, persisted=${result.persistedCount}, '
      'parseMs=${result.metrics.parseDuration.inMilliseconds}, '
      'validationMs=${result.metrics.validationDuration.inMilliseconds}, '
      'persistenceMs=${result.metrics.persistenceDuration.inMilliseconds}, '
      'endToEndMs=${sw.elapsedMilliseconds} ms, '
      'throughput=${(100000 * 1000 / sw.elapsedMilliseconds).round()} rows/s',
    );
  }

  if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  print('Done benchmark.');
}

class _CountingPersistence implements ImportPersistenceAdapter {
  int persisted = 0;
  bool inTx = false;

  @override
  Future<void> beginTransaction() async {
    inTx = true;
  }

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    persisted += rows.length;
    return rows.length;
  }

  @override
  Future<void> commitTransaction() async {
    inTx = false;
  }

  @override
  Future<void> rollbackTransaction() async {
    inTx = false;
  }
}
