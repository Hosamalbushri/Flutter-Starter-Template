import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:csv/csv.dart';

import '../failure/document_failure.dart';
import '../import/import_definition.dart';
import '../import/import_persistence_adapter.dart';
import '../import/import_validation.dart';
import '../model/document_row.dart';
import '../progress/cancellation_token.dart';
import '../progress/document_progress.dart';
import '../xlsx/xlsx_options.dart';
import '../xlsx/xlsx_streaming_reader.dart';
import 'streaming_import_io.dart';
import 'streaming_import_models.dart';
import 'streaming_import_staging.dart';
import 'streaming_row_validator.dart';

/// Long-lived / bounded worker isolate pipeline for incremental document importing.
///
/// Keeps all file reading, decoding, parsing, schema validation, and duplicate
/// tracking inside a dedicated background worker isolate. Only bounded batches
/// are transferred to the persistence coordinator with explicit backpressure,
/// preventing UI isolate starvation and memory explosion.
class StreamingImportWorker {
  const StreamingImportWorker();

  /// Executes the streaming pipeline inside a background worker isolate.
  static Future<StreamingImportResult> execute({
    required String filePath,
    required String format,
    required ImportDefinition definition,
    required ImportPersistenceAdapter persistence,
    StreamingImportOptions options = const StreamingImportOptions(),
    CancellationToken? cancellationToken,
    DocumentProgressCallback? onProgress,
  }) async {
    final endToEndWatch = Stopwatch()..start();
    final persistenceWatch = Stopwatch();

    final file = File(filePath);
    if (!file.existsSync()) {
      throw DocumentValidationFailure('Import file not found: $filePath');
    }
    final byteLength = file.lengthSync();
    definition.validateFileSize(byteLength);

    final cleanFormat = format.toLowerCase().replaceAll('.', '').trim();
    if (cleanFormat != 'csv' && cleanFormat != 'tsv' && cleanFormat != 'json') {
      throw DocumentValidationFailure(
        'Format "$cleanFormat" is not supported by the streaming worker.',
      );
    }

    final workerReceivePort = ReceivePort();
    final isolate = await Isolate.spawn(
      _workerEntryPoint,
      _WorkerInit(
        mainSendPort: workerReceivePort.sendPort,
        filePath: filePath,
        format: cleanFormat,
        definition: definition,
        batchSize: options.persistenceBatchSize,
        maxReportedIssues: options.maxReportedIssues,
      ),
    );

    SendPort? workerCommandPort;
    var transactionOpen = false;
    Future<void>? activeBatchWrite;
    var totalRows = 0;
    var validCount = 0;
    var invalidCount = 0;
    var duplicateCount = 0;
    var persistedCount = 0;
    var maxBatch = 0;
    final allIssues = <CellValidationIssue>[];
    var parseDuration = Duration.zero;
    var validationDuration = Duration.zero;
    var unmappedColumns = const <String>[];

    final completer = Completer<StreamingImportResult>();

    void cleanup() {
      workerReceivePort.close();
      isolate.kill(priority: Isolate.immediate);
    }

    var committing = false;

    Future<void> abortAndRollback(Object error, [StackTrace? stack]) async {
      if (committing) return;
      try {
        if (workerCommandPort != null) {
          workerCommandPort!.send(const _WorkerCancel());
        }
      } on Object catch (_) {}
      try {
        await activeBatchWrite;
      } on Object catch (_) {}
      Object? rollbackError;
      if (transactionOpen) {
        try {
          await persistence.rollbackTransaction();
        } on Object catch (error) {
          rollbackError = error;
        }
        transactionOpen = false;
      }
      cleanup();
      if (!completer.isCompleted) {
        final reportedError = rollbackError == null
            ? error
            : DocumentPersistenceFailure(
                'Import failed ($error) and rollback was incomplete '
                '($rollbackError).',
                rolledBack: false,
                cause: rollbackError,
              );
        if (stack != null) {
          completer.completeError(reportedError, stack);
        } else {
          completer.completeError(reportedError);
        }
      }
    }

    // Handle cancellation
    cancellationToken?.onCancelled(() {
      if (!committing) {
        abortAndRollback(
          const DocumentCancellationFailure('Import cancelled by user.'),
        );
      }
    });

    workerReceivePort.listen((message) async {
      try {
        cancellationToken?.throwIfCancelled();

        if (message is _WorkerReady) {
          workerCommandPort = message.commandPort;
          return;
        }

        if (message is _WorkerBatch) {
          totalRows = message.totalRead;
          validCount = message.validCount;
          invalidCount = message.invalidCount;
          duplicateCount = message.duplicateCount;
          if (message.issues.isNotEmpty &&
              allIssues.length < options.maxReportedIssues) {
            allIssues.addAll(
              message.issues.take(options.maxReportedIssues - allIssues.length),
            );
          }

          if (message.batch.isNotEmpty) {
            if (!transactionOpen) {
              persistenceWatch.start();
              transactionOpen = true;
              await persistence.beginTransaction();
              persistenceWatch.stop();
            }

            persistenceWatch.start();
            final batchWrite = persistence
                .saveChunk(
                  message.batch,
                  cancellationToken: cancellationToken,
                )
                .then((saved) {
                  if (saved != message.batch.length) {
                    throw DocumentPersistenceFailure(
                      'Persistence adapter saved $saved of ${message.batch.length} rows.',
                    );
                  }
                });
            activeBatchWrite = batchWrite;
            await batchWrite;
            activeBatchWrite = null;
            persistenceWatch.stop();
            persistedCount += message.batch.length;
            if (message.batch.length > maxBatch) {
              maxBatch = message.batch.length;
            }
          }

          if (onProgress != null && totalRows > 0) {
            if (totalRows % (options.persistenceBatchSize * 4) == 0 ||
                message.batch.isEmpty) {
              onProgress(
                DocumentProgress(
                  phase: DocumentPhase.validating,
                  current: totalRows,
                  total: definition.maxRows,
                  message: 'Processing row $totalRows...',
                ),
              );
            }
          }

          // Acknowledge backpressure to worker
          workerCommandPort?.send(const _WorkerAck());
          return;
        }

        if (message is _WorkerDone) {
          totalRows = message.totalRead;
          validCount = message.validCount;
          invalidCount = message.invalidCount;
          duplicateCount = message.duplicateCount;
          parseDuration = message.parseDuration;
          validationDuration = message.validationDuration;
          unmappedColumns = message.unmappedColumns;
          if (message.issues.isNotEmpty &&
              allIssues.length < options.maxReportedIssues) {
            allIssues.addAll(
              message.issues.take(options.maxReportedIssues - allIssues.length),
            );
          }

          final canCommit =
              validCount > 0 && (definition.allowPartial || invalidCount == 0);

          if (!canCommit) {
            if (transactionOpen) {
              persistenceWatch.start();
              await persistence.rollbackTransaction();
              persistenceWatch.stop();
              transactionOpen = false;
            }
            endToEndWatch.stop();
            cleanup();
            if (!completer.isCompleted) {
              completer.complete(
                StreamingImportResult(
                  totalRows: totalRows,
                  validCount: validCount,
                  invalidCount: invalidCount,
                  persistedCount: 0,
                  duplicateCount: duplicateCount,
                  issues: List.unmodifiable(allIssues),
                  metrics: StreamingImportMetrics(
                    parseDuration: parseDuration,
                    validationDuration: validationDuration,
                    persistenceDuration: persistenceWatch.elapsed,
                    endToEndDuration: endToEndWatch.elapsed,
                    maxQueuedRows: maxBatch,
                    maxPersistenceBatchRows: maxBatch,
                  ),
                  committed: false,
                  unmappedColumns: List.unmodifiable(unmappedColumns),
                ),
              );
            }
            return;
          }

          if (!transactionOpen && validCount > 0) {
            persistenceWatch.start();
            transactionOpen = true;
            await persistence.beginTransaction();
            persistenceWatch.stop();
          }

          cancellationToken?.throwIfCancelled();
          committing = true;
          if (transactionOpen) {
            try {
              persistenceWatch.start();
              await persistence.commitTransaction();
              persistenceWatch.stop();
              transactionOpen = false;
            } on Object catch (e, st) {
              persistenceWatch.stop();
              committing = false;
              await abortAndRollback(e, st);
              return;
            }
          }
          endToEndWatch.stop();
          cleanup();

          if (!completer.isCompleted) {
            completer.complete(
              StreamingImportResult(
                totalRows: totalRows,
                validCount: validCount,
                invalidCount: invalidCount,
                persistedCount: persistedCount,
                duplicateCount: duplicateCount,
                issues: List.unmodifiable(allIssues),
                metrics: StreamingImportMetrics(
                  parseDuration: parseDuration,
                  validationDuration: validationDuration,
                  persistenceDuration: persistenceWatch.elapsed,
                  endToEndDuration: endToEndWatch.elapsed,
                  maxQueuedRows: maxBatch,
                  maxPersistenceBatchRows: maxBatch,
                ),
                committed: true,
                unmappedColumns: List.unmodifiable(unmappedColumns),
              ),
            );
          }
          return;
        }

        if (message is _WorkerError) {
          final error = switch (message.code) {
            'parse' => DocumentParseFailure(message.message),
            'validation' => DocumentValidationFailure(message.message),
            'cancellation' => DocumentCancellationFailure(message.message),
            _ => DocumentPersistenceFailure(message.message),
          };
          await abortAndRollback(error);
          return;
        }
      } on Object catch (e, st) {
        await abortAndRollback(e, st);
      }
    });

    return completer.future;
  }
}

// -----------------------------------------------------------------------------
// WORKER ISOLATE ENTRYPOINT & EXECUTION
// -----------------------------------------------------------------------------

Future<void> _workerEntryPoint(_WorkerInit init) async {
  final commandPort = ReceivePort();
  init.mainSendPort.send(_WorkerReady(commandPort.sendPort));

  var isCancelled = false;
  Completer<void>? ackCompleter;

  commandPort.listen((command) {
    if (command is _WorkerAck) {
      if (ackCompleter != null && !ackCompleter!.isCompleted) {
        ackCompleter!.complete();
      }
    } else if (command is _WorkerCancel) {
      isCancelled = true;
      if (ackCompleter != null && !ackCompleter!.isCompleted) {
        ackCompleter!.complete();
      }
    }
  });

  final parseWatch = Stopwatch();
  final validationWatch = Stopwatch();

  StreamingDuplicateTracker? duplicateTracker;

  try {
    duplicateTracker = await FileStreamingDuplicateTracker.create();
    final validator = StreamingRowValidator(
      definition: init.definition,
      duplicateTracker: duplicateTracker,
    );

    final file = File(init.filePath);
    final batchSize = init.batchSize;
    var totalRead = 0;
    var validCount = 0;
    var invalidCount = 0;
    var duplicateCount = 0;
    final issues = <CellValidationIssue>[];
    var currentBatch = <DocumentRow>[];

    Future<void> sendBatchAndAwaitAck() async {
      if (isCancelled) {
        throw const DocumentCancellationFailure('Cancelled by user.');
      }
      final batchToSend = currentBatch;
      currentBatch = <DocumentRow>[];
      final batchIssues = issues.toList(growable: false);
      issues.clear();

      ackCompleter = Completer<void>();
      init.mainSendPort.send(
        _WorkerBatch(
          batch: batchToSend,
          totalRead: totalRead,
          validCount: validCount,
          invalidCount: invalidCount,
          duplicateCount: duplicateCount,
          issues: batchIssues,
        ),
      );
      await ackCompleter!.future;
      if (isCancelled) {
        throw const DocumentCancellationFailure('Cancelled by user.');
      }
    }

    if (init.format == 'csv' || init.format == 'tsv') {
      final delimiter = init.format == 'tsv' ? '\t' : ',';
      var firstChunk = true;
      final decodedChunks = file
          .openRead()
          .transform(const Utf8Decoder(allowMalformed: false))
          .map((chunk) {
            if (!firstChunk) return chunk;
            firstChunk = false;
            return chunk.startsWith('\uFEFF') ? chunk.substring(1) : chunk;
          });

      final decoder = Csv(
        autoDetect: false,
        fieldDelimiter: delimiter,
        skipEmptyLines: true,
      ).decoder;

      List<String>? headers;
      var physicalRow = 0;

      parseWatch.start();
      await for (final row in decodedChunks.transform(decoder)) {
        parseWatch.stop();
        if (isCancelled) {
          throw const DocumentCancellationFailure('Cancelled by user.');
        }

        physicalRow++;
        if (headers == null) {
          headers = row
              .map((cell) => cell?.toString().trim() ?? '')
              .toList(growable: false);
          _validateCsvHeaders(headers);
          parseWatch.start();
          continue;
        }

        if (physicalRow <= init.definition.skipHeaderRows) {
          parseWatch.start();
          continue;
        }

        totalRead++;
        final maxRows = init.definition.maxRows;
        if (maxRows != null && totalRead > maxRows) {
          throw DocumentValidationFailure(
            'Document contains more than $maxRows rows.',
          );
        }

        final values = <String, Object?>{};
        for (var idx = 0; idx < headers.length; idx++) {
          values[headers[idx]] = idx < row.length ? row[idx] : null;
        }
        final rawRow = RawImportRow(rowNumber: physicalRow, values: values);

        validationWatch.start();
        final result = validator.validate(rawRow);
        validationWatch.stop();

        if (!result.isValid) {
          invalidCount++;
          if (result.isDuplicate) duplicateCount++;
          if (issues.length < init.maxReportedIssues) {
            issues.addAll(
              result.issues.take(init.maxReportedIssues - issues.length),
            );
          }
        } else {
          validCount++;
          currentBatch.add(result.row!);
          if (currentBatch.length >= batchSize) {
            await sendBatchAndAwaitAck();
          }
        }

        parseWatch.start();
      }
      parseWatch.stop();

      if (headers == null) {
        throw const DocumentParseFailure('CSV document is empty.');
      }
    } else if (init.format == 'json') {
      // Incremental JSON array of objects
      var arrayStarted = false;
      var arrayEnded = false;
      var expectingValue = true;
      var inObject = false;
      var inString = false;
      var escaped = false;
      var depth = 0;
      StringBuffer? objectBuffer;

      final chunks = file.openRead().transform(
        const Utf8Decoder(allowMalformed: false),
      );

      parseWatch.start();
      await for (var chunk in chunks) {
        parseWatch.stop();
        if (isCancelled) {
          throw const DocumentCancellationFailure('Cancelled by user.');
        }

        if (!arrayStarted && chunk.startsWith('\uFEFF')) {
          chunk = chunk.substring(1);
        }

        for (var i = 0; i < chunk.length; i++) {
          final char = chunk[i];
          if (arrayEnded) {
            if (char.trim().isNotEmpty) {
              throw const DocumentParseFailure(
                'Unexpected content after the JSON array.',
              );
            }
            continue;
          }

          if (!arrayStarted) {
            if (char.trim().isEmpty) continue;
            if (char != '[') {
              throw const DocumentParseFailure(
                'Streaming JSON requires a top-level array of objects.',
              );
            }
            arrayStarted = true;
            continue;
          }

          if (!inObject) {
            if (char.trim().isEmpty) continue;
            if (char == ']') {
              arrayEnded = true;
              continue;
            }
            if (!expectingValue) {
              if (char == ',') {
                expectingValue = true;
                continue;
              }
              throw const DocumentParseFailure(
                'Expected a comma between JSON records.',
              );
            }
            if (char != '{') {
              throw const DocumentParseFailure(
                'Every streaming JSON record must be an object.',
              );
            }
            inObject = true;
            expectingValue = false;
            depth = 1;
            objectBuffer = StringBuffer()..write(char);
            continue;
          }

          objectBuffer!.write(char);
          init.definition.validateRecordSize(objectBuffer.length);
          if (escaped) {
            escaped = false;
            continue;
          }
          if (char == r'\') {
            escaped = true;
            continue;
          }
          if (char == '"') {
            inString = !inString;
            continue;
          }
          if (inString) continue;

          if (char == '{') {
            depth++;
          } else if (char == '}') {
            depth--;
            if (depth == 0) {
              inObject = false;
              totalRead++;
              final maxRows = init.definition.maxRows;
              if (maxRows != null && totalRead > maxRows) {
                throw DocumentValidationFailure(
                  'Document contains more than $maxRows rows.',
                );
              }

              final encodedObject = objectBuffer.toString();
              objectBuffer = null;

              Object? decoded;
              try {
                decoded = jsonDecode(encodedObject);
              } on FormatException catch (err) {
                throw DocumentParseFailure(
                  'Malformed JSON object on row $totalRead: ${err.message}',
                );
              }
              if (decoded is! Map<String, dynamic>) {
                throw DocumentParseFailure(
                  'Row $totalRead is not a JSON object.',
                );
              }

              final rawRow = RawImportRow(
                rowNumber: totalRead,
                values: decoded,
              );

              validationWatch.start();
              final result = validator.validate(rawRow);
              validationWatch.stop();

              if (!result.isValid) {
                invalidCount++;
                if (result.isDuplicate) duplicateCount++;
                if (issues.length < init.maxReportedIssues) {
                  issues.addAll(
                    result.issues.take(init.maxReportedIssues - issues.length),
                  );
                }
              } else {
                validCount++;
                currentBatch.add(result.row!);
                if (currentBatch.length >= batchSize) {
                  await sendBatchAndAwaitAck();
                }
              }
            }
          }
        }
        parseWatch.start();
      }
      parseWatch.stop();
    }

    if (currentBatch.isNotEmpty) {
      final canCommit =
          validCount > 0 && (init.definition.allowPartial || invalidCount == 0);
      if (canCommit) {
        await sendBatchAndAwaitAck();
      }
    } else if (init.format == 'xlsx') {
      final source = FileStreamingImportSource(init.filePath);
      const xlsxOptions = XlsxImportOptions();
      parseWatch.start();
      await for (final rawRow in XlsxStreamingReader.parseRows(
        source,
        init.definition,
        xlsxOptions,
        null,
      )) {
        if (isCancelled) {
          throw const DocumentCancellationFailure('Cancelled by user.');
        }
        totalRead++;
        final maxRows = init.definition.maxRows;
        if (maxRows != null && totalRead > maxRows) {
          throw DocumentValidationFailure(
            'Document contains more than $maxRows rows.',
          );
        }

        validationWatch.start();
        final result = validator.validate(rawRow);
        validationWatch.stop();

        if (!result.isValid) {
          invalidCount++;
          if (result.isDuplicate) duplicateCount++;
          if (issues.length < init.maxReportedIssues) {
            issues.addAll(
              result.issues.take(init.maxReportedIssues - issues.length),
            );
          }
        } else {
          validCount++;
          currentBatch.add(result.row!);
          if (currentBatch.length >= batchSize) {
            parseWatch.stop();
            await sendBatchAndAwaitAck();
            parseWatch.start();
          }
        }
      }
      parseWatch.stop();

      final canCommit =
          validCount > 0 && (init.definition.allowPartial || invalidCount == 0);
      if (canCommit) {
        await sendBatchAndAwaitAck();
      }
    }

    init.mainSendPort.send(
      _WorkerDone(
        totalRead: totalRead,
        validCount: validCount,
        invalidCount: invalidCount,
        duplicateCount: duplicateCount,
        issues: issues,
        parseDuration: parseWatch.elapsed,
        validationDuration: validationWatch.elapsed,
        unmappedColumns: validator.unmappedColumns,
      ),
    );
  } on DocumentCancellationFailure catch (e) {
    init.mainSendPort.send(_WorkerError('cancellation', e.message));
  } on DocumentParseFailure catch (e) {
    init.mainSendPort.send(_WorkerError('parse', e.message));
  } on DocumentValidationFailure catch (e) {
    init.mainSendPort.send(_WorkerError('validation', e.message));
  } on Object catch (e, st) {
    init.mainSendPort.send(
      _WorkerError('general', e.toString(), st.toString()),
    );
  } finally {
    commandPort.close();
    try {
      await duplicateTracker?.close();
    } on Object catch (_) {}
  }
}

void _validateCsvHeaders(List<String> headers) {
  final seen = <String>{};
  for (final header in headers) {
    if (header.isEmpty) {
      throw const DocumentParseFailure('CSV headers cannot be empty.');
    }
    if (!seen.add(header)) {
      throw DocumentParseFailure('Duplicate CSV header "$header".');
    }
  }
}

// -----------------------------------------------------------------------------
// INTERNAL MESSAGES
// -----------------------------------------------------------------------------

class _WorkerInit {
  const _WorkerInit({
    required this.mainSendPort,
    required this.filePath,
    required this.format,
    required this.definition,
    required this.batchSize,
    required this.maxReportedIssues,
  });

  final SendPort mainSendPort;
  final String filePath;
  final String format;
  final ImportDefinition definition;
  final int batchSize;
  final int maxReportedIssues;
}

sealed class _WorkerToMainMessage {}

class _WorkerReady extends _WorkerToMainMessage {
  _WorkerReady(this.commandPort);
  final SendPort commandPort;
}

class _WorkerBatch extends _WorkerToMainMessage {
  _WorkerBatch({
    required this.batch,
    required this.totalRead,
    required this.validCount,
    required this.invalidCount,
    required this.duplicateCount,
    required this.issues,
  });

  final List<DocumentRow> batch;
  final int totalRead;
  final int validCount;
  final int invalidCount;
  final int duplicateCount;
  final List<CellValidationIssue> issues;
}

class _WorkerDone extends _WorkerToMainMessage {
  _WorkerDone({
    required this.totalRead,
    required this.validCount,
    required this.invalidCount,
    required this.duplicateCount,
    required this.issues,
    required this.parseDuration,
    required this.validationDuration,
    required this.unmappedColumns,
  });

  final int totalRead;
  final int validCount;
  final int invalidCount;
  final int duplicateCount;
  final List<CellValidationIssue> issues;
  final Duration parseDuration;
  final Duration validationDuration;
  final List<String> unmappedColumns;
}

class _WorkerError extends _WorkerToMainMessage {
  _WorkerError(this.code, this.message, [this.stackTrace]);
  final String code;
  final String message;
  final String? stackTrace;
}

sealed class _MainToWorkerCommand {
  const _MainToWorkerCommand();
}

class _WorkerAck extends _MainToWorkerCommand {
  const _WorkerAck();
}

class _WorkerCancel extends _MainToWorkerCommand {
  const _WorkerCancel();
}
