# Phase 08-C — True Streaming Import & Bounded Memory Report

Date: 2026-10-24

## Certification status

The additive engine path is proven bounded for CSV and for a top-level JSON
array of objects: the 100,000-row test never constructs an `ImportPlan` or a
list containing every `DocumentRow`. The queue peaked at 8 rows, persistence
batches peaked at 250 rows, duplicate tracking used a fixed 2 MiB Bloom filter,
a 1,024-key recent cache, and an exact disk log, and ObjectBox commands were
staged on disk before one native transaction.

The application as a whole is **not declared TRUE STREAMING CERTIFIED**:

- XLSX remains full-memory because `excel_plus` expands ZIP entries and
  worksheet XML internally.
- The current Import Wizard still uses the legacy byte-list/`ImportPlan` flow;
  the streaming path is additive and is exposed through `ImportJobManager`, but
  feature persistence adapters and the Wizard have not yet migrated to it.
- Profile-mode throughput under continuous navigation/search interaction is
  materially slower than the Phase 08-B full-memory baseline.
- Dart heap and retained-object snapshots were not captured. RSS is not a
  substitute for those measurements.

## Architecture

```text
File.openRead()
      |
      v
incremental CSV / JSON parser
      |
      v
BoundedAsyncQueue<RawImportRow> (capacity 8, producer backpressure)
      |
      v
single-row schema validation + feature duplicate-key normalization
      |
      v
ImportPersistenceAdapter batches (maximum 250 DocumentRow objects)
      |
      v
bounded on-disk transaction staging
      |
      v
one ObjectBox write transaction in a worker isolate
      |
      +-- success: commit + delete staging/log files
      +-- error/cancel: rollback + delete staging/log files
```

Parsing, validation, and persistence have separate timers. Their stages are
connected rather than materialized as whole-file lists. The database adapter
owns durable transaction staging; database uniqueness remains the final guard
against concurrent writers.

## Environment and method

- Device: Samsung SM-G986U, Android 13 / API 33, arm64.
- Flutter 3.44.4 stable, Dart 3.12.2.
- Mode: `flutter drive --profile --no-dds --flavor dev`.
- Input: 100,000 unique CSV records, 4,466,683 bytes, alternating Arabic and
  English titles.
- Three repetitions, each with a fresh real ObjectBox store.
- UI load: repeated destination taps plus Arabic/English search entry for the
  entire import.
- RSS sampled every 5 ms. Frame timings came from Flutter's
  `SchedulerBinding` timing callback.
- ObjectBox persistence used a bounded disk command log and one
  `runInTransactionAsync` transaction; no 100,000-entity list was created.

Reproduction:

```sh
flutter drive --profile --no-dds --flavor dev \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/streaming_import_performance_test.dart \
  -d R5CN219FC7T --dart-define=FLAVOR=dev
```

Raw results are written to `build/integration_response_data.json`.

## Device results

| Metric | Run 1 | Run 2 | Run 3 | P50 | P95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Parse | 22,118 ms | 27,583 ms | 22,707 ms | 22,707 ms | 27,583 ms |
| Validation | 64,181 ms | 64,436 ms | 65,349 ms | 64,436 ms | 65,349 ms |
| Persistence total | 29,116 ms | 28,807 ms | 27,918 ms | 28,807 ms | 29,116 ms |
| ObjectBox commit only | 1,464 ms | 1,453 ms | 1,472 ms | 1,464 ms | 1,472 ms |
| End-to-end | 115,417 ms | 120,828 ms | 115,977 ms | 115,977 ms | 120,828 ms |
| Throughput | 866 rows/s | 828 rows/s | 862 rows/s | 862 rows/s | 866 rows/s |
| Peak RSS | 368,857,088 | 371,785,728 | 373,305,344 bytes | 371,785,728 | 373,305,344 |
| UI response P50 | 18.813 ms | 18.748 ms | 18.719 ms | 18.748 ms | 18.813 ms |
| UI response P95 | 23.740 ms | 22.157 ms | 24.046 ms | 23.740 ms | 24.046 ms |
| UI frame P50 | 1.080 ms | 1.091 ms | 1.087 ms | 1.087 ms | 1.091 ms |
| UI frame P95 | 2.689 ms | 2.696 ms | 2.681 ms | 2.689 ms | 2.696 ms |
| Raster frame P50 | 1.517 ms | 1.535 ms | 1.538 ms | 1.535 ms | 1.538 ms |
| Raster frame P95 | 2.832 ms | 2.903 ms | 2.973 ms | 2.903 ms | 2.973 ms |

Sample counts: 5,324 UI-response samples and 15,971 frame samples across the
three runs. Every run stored exactly 100,000 rows. Queue depth was at most 8
and persistence batch size was at most 250 in every run.

The first-run RSS increase was 63,696,896 bytes (60.7 MiB). Later RSS deltas
started from a warmed process and are not directly comparable to a cold run.
Peak RSS P50 was 354.6 MiB.

## Comparison with Phase 08-B

| Metric | Phase 08-B full-memory | Phase 08-C bounded P50 | Result |
| --- | ---: | ---: | --- |
| End-to-end | ~2,161 ms | 115,977 ms | major regression |
| ObjectBox commit | 634 ms | 1,464 ms | slower bounded disk replay |
| Peak RSS | 430,592,000 bytes | 371,785,728 bytes | 58,806,272 bytes lower |
| RSS increase (cold run) | 142,503,936 bytes | 63,696,896 bytes | 78,807,040 bytes lower |
| UI response P50 | 21.523 ms | 18.748 ms | lower |
| UI response P95 | 48.416 ms | 23.740 ms | lower |

The memory and UI-tail results improved, but the import duration did not. The
comparison must be read with its sample counts: Phase 08-B completed quickly
and produced 29 UI samples, while Phase 08-C produced thousands of samples
under continuous interaction. The remaining bottleneck is row-by-row stream
event and validation work on the UI isolate, not the native database commit.

An intermediate two-file staging design measured 110–122 seconds and was
removed. Removing those complete disk passes and synchronous fast-path
duplicate checks improved the isolated host 100,000-row test from about 12
seconds to about 4 seconds, but did not materially improve the device test
under continuous UI pressure.

## Data-integrity evidence

- Parse failure after an emitted valid row: no commit.
- Validation failure and duplicate within the file: no transaction when no
  committable batch exists.
- Forced write failure after earlier batches: transaction rolled back.
- Retry after the forced failure: 1,000 rows stored once.
- Existing/concurrent UUID conflict: the new transaction rolled back and the
  one pre-existing row remained.
- Cancellation during an in-flight commit: the future does not resolve until
  commit returns; a completed commit is reported as completed, not cancelled.
- Duplicate keys use an exact disk record. Bloom false positives only trigger
  an exact comparison; Bloom membership alone never declares a duplicate.
- A feature can inject its canonical key function. Database constraints or a
  transactional upsert are still required for concurrency safety.
- `DuplicatePolicy.create` is not claimed to be idempotent.
- Temporary transaction and duplicate-log resources are closed and deleted on
  success, validation failure, parsing failure, persistence failure, and
  cancellation paths.

The real-device integrity subtest verified rollback, retry, and a native
ObjectBox uniqueness conflict. Cancellation semantics and failure injection
are also covered by deterministic engine tests; cancellation latency was not
captured as a reliable device percentile and remains a gap.

## Format support limits

| Format | Bounded streaming support | Limits |
| --- | --- | --- |
| CSV/TSV | Yes | Incremental UTF-8 and CSV decoding, BOM handling, quoted/multiline rows according to `package:csv`; one logical row per stream event. |
| JSON | Yes, restricted | Only a top-level array whose elements are objects. Only the current object is buffered. Wrapper objects such as `{ "data": [...] }` continue through the legacy full-memory adapter. |
| XLSX | No | Current `excel_plus` path decompresses worksheet content in memory. The streaming capability marker explicitly rejects certification. |

Arabic/English CSV and fragmented UTF-8 JSON are covered. Legacy Phase 08-B
tests retain small/large/corrupt CSV, JSON, and XLSX coverage. The new bounded
path has not been device-certified for a 100,000-row JSON file.

## Modified files for Phase 08-C

- `packages/document_engine/lib/document_engine.dart`
- `packages/document_engine/lib/src/csv/csv_streaming_import_adapter.dart`
- `packages/document_engine/lib/src/json/json_streaming_import_adapter.dart`
- `packages/document_engine/lib/src/xlsx/xlsx_streaming_import_adapter.dart`
- `packages/document_engine/lib/src/streaming/bounded_async_queue.dart`
- `packages/document_engine/lib/src/streaming/streaming_import_adapter.dart`
- `packages/document_engine/lib/src/streaming/streaming_import_models.dart`
- `packages/document_engine/lib/src/streaming/streaming_import_pipeline.dart`
- `packages/document_engine/lib/src/streaming/streaming_import_staging.dart`
- `packages/document_engine/lib/src/streaming/streaming_import_io.dart`
- `packages/document_engine/lib/src/streaming/streaming_import_io_stub.dart`
- `packages/document_engine/lib/src/streaming/streaming_row_validator.dart`
- `packages/document_engine/lib/src/job/import_job_manager.dart`
- `packages/document_engine/test/streaming_import_test.dart`
- `packages/document_engine/test/import_job_manager_test.dart`
- `integration_test/streaming_import_performance_test.dart`

No dependency, state-management framework, navigation system, or existing
public import interface was replaced. No commit, push, or merge was performed.

## Regression results

- `document_engine`: 109 tests passed.
- Bookmarks package: 116 tests passed.
- Collections package: 66 tests passed.
- Root `flutter analyze`: no issues.
- Real-device Profile test: three 100,000-row imports passed; 300,000 total
  rows verified across fresh ObjectBox stores.

## Remaining work

1. Move CSV/JSON parsing and schema validation to a bounded worker-isolate
   protocol or batch stream; current per-row events execute on the UI isolate
   and dominate elapsed time under sustained interaction.
2. Implement feature-specific streaming persistence for Bookmarks and
   Collections, including relationship staging and the existing URL/name
   normalization, then connect the Import Wizard to file paths instead of
   `withData` byte payloads.
3. Capture Dart heap, retained objects after GC, and allocation profiles through
   the VM service/DevTools. Only RSS was measured here.
4. Add a device cancellation-latency distribution, a 100,000-row JSON device
   run, and larger datasets after the UI-isolate bottleneck is removed.
5. XLSX cannot be true streaming without a different decoding strategy. No new
   dependency was added because approval is required.
6. Collection-name and canonical-URL uniqueness still require database-level
   constraints or transactional upsert to be safe against writers outside the
   feature atomic coordinator.
