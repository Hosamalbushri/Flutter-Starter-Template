import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:database/database.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _rowCount = 100000;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'imports 100,000 CSV records into ObjectBox while the UI remains usable',
    (tester) async {
      final directory = await Directory.systemTemp.createTemp(
        'phase_08_import_',
      );
      final store = await openStore(directory: directory.path);
      final persistence = _ObjectBoxBookmarkImportPersistence(store);
      final rss = _RssSampler()..start();

      try {
        await tester.pumpWidget(const _ResponsiveImportHarness());
        await tester.pumpAndSettle();

        final bytes = _buildCsv(_rowCount);
        final definition = ImportDefinition(
          targetDefinition: DocumentDefinition(
            id: 'bookmarks-certification',
            title: 'Bookmarks certification',
            columns: [
              DocumentColumn.integer(
                id: 'id',
                label: 'ID',
                isRequired: true,
                isUnique: true,
              ),
              DocumentColumn.text(
                id: 'title',
                label: 'Title',
                isRequired: true,
              ),
              DocumentColumn.text(
                id: 'url',
                label: 'URL',
                isRequired: true,
                isUnique: true,
              ),
            ],
          ),
        );

        final parsingAndValidation = Stopwatch()..start();
        final planFuture = const CsvImportAdapter().preparePlan(
          bytes,
          definition,
        );
        final validationUiLatencies = await _exerciseUiUntilComplete(
          tester,
          planFuture,
        );
        final plan = await planFuture;
        parsingAndValidation.stop();
        expect(plan.validCount, _rowCount);

        final service = StandardDocumentEngineService();
        final databaseWrite = Stopwatch()..start();
        final writeFuture = service.executeImport(
          plan,
          persistence,
          chunkSize: 500,
        );
        final writeUiLatencies = await _exerciseUiUntilComplete(
          tester,
          writeFuture,
        );
        final imported = await writeFuture;
        databaseWrite.stop();
        rss.stop();

        expect(imported, _rowCount);
        expect(store.box<BookmarkEntity>().count(), _rowCount);
        final allUiLatencies = [
          ...validationUiLatencies,
          ...writeUiLatencies,
        ];

        binding.reportData ??= <String, dynamic>{};
        binding.reportData!['phase_08_import_100k'] = <String, dynamic>{
          'rows': _rowCount,
          'fileBytes': bytes.length,
          'parseAndValidateMs': parsingAndValidation.elapsedMilliseconds,
          'writeAndCommitMs': databaseWrite.elapsedMilliseconds,
          'objectBoxCommitMs': persistence.commitElapsed.inMilliseconds,
          'writeRowsPerSecond': persistence.commitElapsed.inMicroseconds == 0
              ? 0
              : (_rowCount * 1000000 / persistence.commitElapsed.inMicroseconds)
                    .round(),
          'peakRssBytes': rss.peakBytes,
          'rssIncreaseBytes': rss.peakBytes - rss.baselineBytes,
          'uiSamples': allUiLatencies.length,
          'uiResponseP50Ms': _percentile(allUiLatencies, 0.50),
          'uiResponseP95Ms': _percentile(allUiLatencies, 0.95),
          'storedRows': store.box<BookmarkEntity>().count(),
        };

        expect(allUiLatencies, isNotEmpty);
      } finally {
        rss.stop();
        store.close();
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

List<int> _buildCsv(int rowCount) {
  final buffer = StringBuffer('id,title,url\n');
  for (var index = 0; index < rowCount; index++) {
    final title = index.isEven ? 'عنصر $index' : 'Item $index';
    buffer.writeln('$index,$title,https://example.com/$index');
  }
  return utf8.encode(buffer.toString());
}

Future<List<double>> _exerciseUiUntilComplete<T>(
  WidgetTester tester,
  Future<T> operation,
) async {
  var complete = false;
  (Object, StackTrace)? failure;
  unawaited(
    operation.then<void>(
      (_) => complete = true,
      onError: (Object error, StackTrace stackTrace) {
        failure = (error, stackTrace);
        complete = true;
      },
    ),
  );

  final latencies = <double>[];
  var destination = 0;
  while (!complete) {
    destination = destination == 0 ? 1 : 0;
    final stopwatch = Stopwatch()..start();
    await tester.tap(find.byKey(ValueKey('destination-$destination')));
    await tester.pump();
    stopwatch.stop();
    latencies.add(stopwatch.elapsedMicroseconds / 1000);

    await tester.enterText(
      find.byKey(const ValueKey('import-search')),
      destination == 0 ? 'بحث' : 'search',
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (failure case (final error, final stackTrace)) {
    Error.throwWithStackTrace(error, stackTrace);
  }
  return latencies;
}

double _percentile(List<double> samples, double percentile) {
  if (samples.isEmpty) return 0;
  final sorted = [...samples]..sort();
  final index = ((sorted.length - 1) * percentile).round();
  return double.parse(sorted[index].toStringAsFixed(3));
}

class _RssSampler {
  late final int baselineBytes;
  int peakBytes = 0;
  Timer? _timer;

  void start() {
    baselineBytes = ProcessInfo.currentRss;
    peakBytes = baselineBytes;
    _timer = Timer.periodic(const Duration(milliseconds: 5), (_) {
      final current = ProcessInfo.currentRss;
      if (current > peakBytes) peakBytes = current;
    });
  }

  void stop() {
    final current = ProcessInfo.currentRss;
    if (current > peakBytes) peakBytes = current;
    _timer?.cancel();
    _timer = null;
  }
}

class _ObjectBoxBookmarkImportPersistence implements ImportPersistenceAdapter {
  _ObjectBoxBookmarkImportPersistence(Store store)
    : _box = store.box<BookmarkEntity>();

  final Box<BookmarkEntity> _box;
  final List<BookmarkEntity> _staging = [];
  Duration commitElapsed = Duration.zero;

  @override
  Future<void> beginTransaction() async => _staging.clear();

  @override
  Future<int> saveChunk(
    List<DocumentRow> rows, {
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    final now = DateTime.now().toUtc();
    for (final row in rows) {
      final sourceId = row['id'].asInt!;
      _staging.add(
        BookmarkEntity(
          uuid: 'cert-$sourceId',
          title: row['title'].asString!,
          url: row['url'].asString!,
          description: '',
          tags: const [],
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await Future<void>.delayed(Duration.zero);
    cancellationToken?.throwIfCancelled();
    return rows.length;
  }

  @override
  Future<void> commitTransaction() async {
    final stopwatch = Stopwatch()..start();
    await _box.putManyAsync(_staging);
    stopwatch.stop();
    commitElapsed = stopwatch.elapsed;
    _staging.clear();
  }

  @override
  Future<void> rollbackTransaction() async => _staging.clear();
}

class _ResponsiveImportHarness extends StatefulWidget {
  const _ResponsiveImportHarness();

  @override
  State<_ResponsiveImportHarness> createState() =>
      _ResponsiveImportHarnessState();
}

class _ResponsiveImportHarnessState extends State<_ResponsiveImportHarness> {
  int index = 0;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: Text(index == 0 ? 'Import' : 'Search')),
      body: const Padding(
        padding: EdgeInsets.all(16),
        child: TextField(
          key: ValueKey('import-search'),
          decoration: InputDecoration(labelText: 'Search'),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            key: ValueKey('destination-0'),
            icon: Icon(Icons.file_upload_outlined),
            label: 'Import',
          ),
          NavigationDestination(
            key: ValueKey('destination-1'),
            icon: Icon(Icons.search),
            label: 'Search',
          ),
        ],
      ),
    ),
  );
}
