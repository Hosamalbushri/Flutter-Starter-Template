// CLI benchmark tool prints profiling metrics directly to stdout.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:csv/csv.dart';
import 'package:document_engine/document_engine.dart';

void main() async {
  final tempDir = await Directory.systemTemp.createTemp('profiling_phase08d_');
  final csvFile = File('${tempDir.path}/test-100k.csv');
  print('Generating 100,000-row test CSV file...');
  final genWatch = Stopwatch()..start();
  final sink = csvFile.openWrite()..writeln('id,title,url');
  for (var i = 0; i < 100000; i++) {
    sink.writeln('$i,${i.isEven ? "عنصر" : "Item"} $i,https://example.com/$i');
    if (i % 10000 == 0) await sink.flush();
  }
  await sink.close();
  genWatch.stop();
  final fileSizeBytes = csvFile.lengthSync();
  print('Generated $fileSizeBytes bytes in ${genWatch.elapsedMilliseconds} ms');

  // Step 1: File openRead streaming throughput alone
  {
    final sw = Stopwatch()..start();
    var bytesCount = 0;
    await for (final chunk in csvFile.openRead()) {
      bytesCount += chunk.length;
    }
    sw.stop();
    print(
      'STEP 1: File.openRead() raw bytes: $bytesCount bytes in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 2: File openRead + UTF-8 decode
  {
    final sw = Stopwatch()..start();
    var charsCount = 0;
    await for (final chunk in csvFile.openRead().transform(utf8.decoder)) {
      charsCount += chunk.length;
    }
    sw.stop();
    print(
      'STEP 2: File.openRead() + UTF-8 decode: $charsCount chars in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 3: File openRead + UTF-8 decode + CSV chunk decoder
  {
    final sw = Stopwatch()..start();
    var rowsCount = 0;
    final stream = csvFile
        .openRead()
        .transform(utf8.decoder)
        .transform(Csv().decoder);
    await for (final _ in stream) {
      rowsCount++;
    }
    sw.stop();
    print(
      'STEP 3: File + UTF-8 + CSV decode: $rowsCount rows in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 4: CsvStreamingImportAdapter parseRows
  {
    final sw = Stopwatch()..start();
    var rowsCount = 0;
    const adapter = CsvStreamingImportAdapter();
    final source = FileStreamingImportSource(csvFile.path);
    final def = _createDefinition();
    await for (final _ in adapter.parseRows(source, def)) {
      rowsCount++;
    }
    sw.stop();
    print(
      'STEP 4: CsvStreamingImportAdapter.parseRows: $rowsCount rows in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 5: BoundedAsyncQueue row-by-row with capacity 8 (Phase 08-C design)
  {
    final sw = Stopwatch()..start();
    final queue = BoundedAsyncQueue<int>(8);
    var taken = 0;
    final producer = () async {
      for (var i = 0; i < 100000; i++) {
        await queue.add(i);
      }
      queue.close();
    }();
    while (true) {
      final item = await queue.take();
      if (item == null) break;
      taken++;
    }
    await producer;
    sw.stop();
    print(
      'STEP 5: BoundedAsyncQueue<int>(8) ping-pong 100k items: $taken items in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 5b: BoundedAsyncQueue with batch size 250 (batch queueing)
  {
    final sw = Stopwatch()..start();
    final queue = BoundedAsyncQueue<List<int>>(8);
    var taken = 0;
    final producer = () async {
      var batch = <int>[];
      for (var i = 0; i < 100000; i++) {
        batch.add(i);
        if (batch.length == 250) {
          await queue.add(batch);
          batch = <int>[];
        }
      }
      if (batch.isNotEmpty) await queue.add(batch);
      queue.close();
    }();
    while (true) {
      final batch = await queue.take();
      if (batch == null) break;
      taken += batch.length;
    }
    await producer;
    sw.stop();
    print(
      'STEP 5b: BoundedAsyncQueue<List<int>>(8) batches of 250: $taken items in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 6: Schema validation alone without duplicate tracking
  {
    final def = _createDefinition();
    final dummyTracker = _NoOpDuplicateTracker();
    final validator = StreamingRowValidator(
      definition: def,
      duplicateTracker: dummyTracker,
    );
    final rawRows = List.generate(
      100000,
      (i) => RawImportRow(
        rowNumber: i + 1,
        values: {'id': i, 'title': 'Item $i', 'url': 'https://example.com/$i'},
      ),
    );
    final sw = Stopwatch()..start();
    for (var i = 0; i < 100000; i++) {
      validator.validate(rawRows[i]);
    }
    sw.stop();
    print(
      'STEP 6: StreamingRowValidator.validate alone (100k rows): in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 7: FileStreamingDuplicateTracker alone (100k keys)
  {
    final tracker = await FileStreamingDuplicateTracker.create();
    final sw = Stopwatch()..start();
    for (var i = 0; i < 100000; i++) {
      tracker.contains('url', 'https://example.com/$i');
      tracker.add('url', 'https://example.com/$i');
    }
    tracker.close();
    sw.stop();
    print(
      'STEP 7: FileStreamingDuplicateTracker (100k keys add/contains): in ${sw.elapsedMicroseconds / 1000} ms',
    );
  }

  // Step 8: NDJSON Disk Staging (like _DiskStagedObjectBoxPersistence.saveChunk)
  {
    final stageFile = File('${tempDir.path}/rows.ndjson');
    final sink = stageFile.openWrite();
    final sw = Stopwatch()..start();
    var pendingBytes = 0;
    for (var i = 0; i < 100000; i++) {
      final line =
          '${jsonEncode({"id": i, "title": "Item $i", "url": "https://example.com/$i"})}\n';
      sink.write(line);
      pendingBytes += utf8.encode(line).length;
      if (pendingBytes >= 64 * 1024) {
        await sink.flush();
        pendingBytes = 0;
      }
    }
    await sink.flush();
    await sink.close();
    sw.stop();
    print(
      'STEP 8: NDJSON Disk Staging serialization (100k rows): in ${sw.elapsedMicroseconds / 1000} ms',
    );
    if (stageFile.existsSync()) stageFile.deleteSync();
  }

  // Step 9: Inter-isolate message sending (row-by-row vs batches of 250, 500, 1000)
  {
    // Row by row
    {
      final receivePort = ReceivePort();
      final isolate = await Isolate.spawn(
        _rowSenderIsolate,
        receivePort.sendPort,
      );
      final sw = Stopwatch()..start();
      var received = 0;
      await for (final msg in receivePort) {
        if (msg == null) break;
        received++;
      }
      sw.stop();
      receivePort.close();
      isolate.kill();
      print(
        'STEP 9a: Isolate row-by-row message transfer ($received messages): in ${sw.elapsedMicroseconds / 1000} ms',
      );
    }

    // Batches of 500
    {
      final receivePort = ReceivePort();
      final isolate = await Isolate.spawn(
        _batchSenderIsolate,
        receivePort.sendPort,
      );
      final sw = Stopwatch()..start();
      var received = 0;
      await for (final msg in receivePort) {
        if (msg == null) break;
        received += (msg as List).length;
      }
      sw.stop();
      receivePort.close();
      isolate.kill();
      print(
        'STEP 9b: Isolate batch transfer ($received rows in batches of 500): in ${sw.elapsedMicroseconds / 1000} ms',
      );
    }
  }

  if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  print('Profiling complete.');
}

void _rowSenderIsolate(SendPort sendPort) {
  for (var i = 0; i < 100000; i++) {
    sendPort.send({
      'id': i,
      'title': 'Item $i',
      'url': 'https://example.com/$i',
    });
  }
  sendPort.send(null);
}

void _batchSenderIsolate(SendPort sendPort) {
  var batch = <Map<String, Object?>>[];
  for (var i = 0; i < 100000; i++) {
    batch.add({'id': i, 'title': 'Item $i', 'url': 'https://example.com/$i'});
    if (batch.length == 500) {
      sendPort.send(batch);
      batch = <Map<String, Object?>>[];
    }
  }
  if (batch.isNotEmpty) sendPort.send(batch);
  sendPort.send(null);
}

class _NoOpDuplicateTracker implements StreamingDuplicateTracker {
  @override
  void add(String namespace, String value) {}
  @override
  bool contains(String namespace, String value) => false;
  @override
  void close() {}
}

ImportDefinition _createDefinition() => ImportDefinition(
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
