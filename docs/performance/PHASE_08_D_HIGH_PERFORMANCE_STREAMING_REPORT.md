# Phase 08-D — Streaming Worker Integration Report

Date: 2026-10-26

> **Interim report superseded:** Phase 08-D1 recovered the device results and
> identified a stale Phase 08-C native library inside the profile APK. The
> current direct engine A/B did not show a Worker end-to-end speedup. See
> [Phase 08-D1 evidence recovery](PHASE_08_D1_PERFORMANCE_EVIDENCE_RECOVERY.md)
> for the valid run, raw JSON, and current certification status.

## Status

The bounded worker and production entry points are implemented, but this phase
is **not performance-certified or production-ready**. The profile integration
test completed on the attached Samsung SM-G986U and its assertions passed, but
the driver artifact at `build/integration_response_data.json` still contains
the earlier Phase 08-C payload rather than the Phase 08-D report key. I am not
using those values as Phase 08-D results. Dart heap, VM CPU samples, and
per-stage timeline traces were not captured.

## Proven Phase 08-C bottleneck

Phase 08-C's same-device profile report measured three 100,000-row runs under
continuous UI interaction. Its P50 was 115,977 ms end to end (862 rows/s):

| Phase 08-C stage | P50 | What the timer includes |
| --- | ---: | --- |
| Parse | 22,707 ms | File stream delivery, UTF-8 decoding, and incremental CSV parsing |
| Validation | 64,436 ms | Schema validation, normalization, and duplicate tracking on the UI isolate |
| Persistence total | 28,807 ms | Staging writes and persistence/replay work |
| ObjectBox commit | 1,464 ms | Native transaction commit portion only |

The largest measured cost was validation on the UI isolate. Parsing also ran
there and consumed about 23 seconds. ObjectBox commit itself was a small part
of the total. This identifies the main regression as row-at-a-time CPU work on
the UI isolate, with row-level stream handoff and staging adding further cost;
the existing timers do not separate those sub-costs.

## Implemented flow

```text
FilePicker path
    -> StreamingImportSource
    -> worker isolate: file read + incremental CSV/JSON parse
    -> worker isolate: schema validation + duplicate checks
    -> one bounded batch message
    -> main isolate ACK only after batch persistence completes
    -> progress update to ImportJobManager / UI
    -> ObjectBox-backed feature persistence
```

The ACK forms backpressure: the worker cannot send the next batch until the
previous batch has finished persistence. The fallback stream path remains for
memory-backed sources, unsupported formats, and platform cases without a file
path. At most one bounded batch message is in flight. The queued-row metric
counts rows in that batch; batch size is also reported independently.
Cancellation waits for an active `saveChunk` before rollback.

## Changes in this phase

- Added progress callbacks from the worker/pipeline into `ImportJobManager`.
- Added retryable path-backed streaming jobs without retaining file bytes;
  successful jobs release their executor, while failed/cancelled jobs retain
  it until retry or history cleanup.
- Wired the Guided Import Wizard into Import Center and Operations Center.
  Background jobs continue when the wizard closes.
- Bookmarks and Collections pickers now pass local CSV/JSON paths to streaming
  import instead of calling `readAsBytes()`. XLSX and pathless selections keep
  the legacy bytes route. Preloaded-byte APIs remain supported.
- Adjusted the Profile comparison to use the same 100,000-row CSV, fresh
  ObjectBox stores, 500-row persistence batches, and direct ObjectBox batch
  persistence in both row-by-row and worker runs. The test runs five times in
  each quiet and active-interaction mode and verifies all 100,000 records.
- Added a streaming-job retry regression test and corrected worker queue-depth
  reporting.

## Measurements and limits

| Metric | Phase 08-C evidence | Phase 08-D evidence |
| --- | --- | --- |
| End-to-end, throughput, phase P50/P95 | 3 runs; see table above | Test completed, but no valid result artifact was collected |
| Peak RSS | Phase 08-C P50 371,785,728 bytes | One live sample was about 395 MB RSS; it is not a peak or comparable result |
| Dart heap / retained objects | Not captured | Not captured |
| UI and raster frames | Phase 08-C interaction timings are in the Phase 08-C report | New frame samples were collected by the test, but the result report was not retrieved |
| Read vs parser time | Combined | Not separated |
| Schema vs duplicate time | Combined | Not separated |
| Inter-isolate transfer vs persistence wait | Not separated | Not separated |
| Staging write vs transaction replay | Total plus commit-only in Phase 08-C | The worker comparison uses direct batch persistence; no staging/replay sweep was certified |
| Progress stream cost | Not separated | Not separated |

The current profile test does not capture a VM CPU profile or an isolated
timeline for these sub-stages. Run it with a working response-data export and
capture the VM allocation/CPU profile before claiming an improvement over the
Phase 08-C 116-second result.

## Integrity and remaining work

- The document-engine streaming tests cover 100,000 rows, bounded batches,
  parse/validation rollback, retry, cancellation during commit, and a database
  uniqueness conflict.
- Bookmarks and Collections streaming persistence tests pass, including
  rollback, retry, duplicate policy behavior, and bookmark/collection links.
- The real-device profile test completed with its 100,000-row persistence and
  integrity assertions passing. Its aggregate metrics could not be recovered
  from the driver output, so this is integrity evidence only.
- The database has UUID uniqueness constraints. Canonical bookmark URL and
  case-normalized collection-name uniqueness still rely on application-level
  checks and are not protected against every concurrent writer.
- At the time of the Phase 08-D run, XLSX still used the legacy buffered path.
  Since then, a bounded XLSX worksheet reader and durable ObjectBox import
  staging have been implemented (see
  [Import development completion](IMPORT_DEVELOPMENT_COMPLETION.md)). JSON
  streaming remains limited to a top-level array of objects; wrapper objects
  use legacy parsing.
- The main Document Center legacy flow remains available. The Guided Wizard is
  now an explicit path for delegates that advertise streaming support, so the
  app is not declared production-ready by this report.

## Verification

- `dart analyze` on changed import/worker/UI/test files: no issues.
- `flutter test packages/document_engine/test/streaming_import_test.dart`:
  passed (11 tests).
- `flutter test packages/document_engine/test/import_job_manager_test.dart`:
  passed (10 tests).
- Bookmarks streaming persistence adapter tests: passed (6 tests).
- Collections streaming persistence adapter tests: passed (5 tests).
- Phase 08-D real-device Profile test: assertions passed; metrics export is
  unresolved as described above.
