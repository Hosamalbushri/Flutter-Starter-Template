# Phase 08-D1 — Performance Evidence Recovery

Date: 2026-10-26 05:56 UTC  
Status: **evidence recovered for the direct engine A/B only; Phase 08-D is not Performance Certified.**

## Result export root cause and fix

The old `build/integration_response_data.json` was written on 2026-10-26 at
08:25 +03 and contained only `phase_08_c_streaming_100k`. A passing device test
was not evidence that its metrics reached the host. The default Flutter driver
accepted arbitrary `Response.data` and rewrote a fixed filename without
checking the payload, run identity, or age.

The mismatch was traced further: the profile APK built on 2026-10-26 still
contained a `libapp.so` from 2026-10-23. Flutter's intermediate app library
contained the Phase 08-D key, but Gradle's stale
`build/app/intermediates/stripped_native_libs/devProfile/.../libapp.so` was
packaged into the APK. The device therefore ran the old Phase 08-C target.
The strict driver exposed this by receiving exactly
`[phase_08_c_streaming_100k]` after the old target passed.

The fix adds a Phase 08-D result contract and a dedicated driver. It requires
the Phase 08-D key, schema version, result contract, unique run ID, fresh device
timestamp, and exactly five samples in each A/B condition. It writes an
immutable `build/performance_evidence/phase_08_d/<runId>.json`, verifies the
JSON after writing, and only then replaces the conventional
`build/integration_response_data.json`. Missing, stale, malformed, or
incomplete output fails the driver. A clean Flutter build was required to
remove stale Gradle native outputs; the packaged APK was inspected and
contained the D key before installation.

Current run ID: `08d-1792994198113419-18f7a0f1`  
Device report time: `2026-10-26T05:56:38.113419Z`  
Device: Samsung SM-G986U, Android 13 / API 33  
Input: generated CSV, 100,000 rows, 4,466,683 bytes  
APK SHA-256: `6f4c9407bbcb0d65e2b2e2a5f981309ad48f9f73c32ea38ba299400378ebf285`

The complete raw host response, including all per-run values and sample
counts, is checked in at
[`phase_08_d1_run_08d-1792994198113419-18f7a0f1.json`](phase_08_d1_run_08d-1792994198113419-18f7a0f1.json).

## Direct engine A/B results

Both conditions used the same generated file, a fresh ObjectBox store for each
run, 100,000 rows, 500-row persistence batches, and the same device/profile
APK. Five runs were performed per condition and interaction mode. “No worker”
means `StreamingImportPipeline(useWorkerIsolate: false)`; it is a row-by-row
engine control, **not** the application’s old `ImportPlan` production path.

P50/P95 below are calculated across the five per-run samples with the test's
nearest-index percentile rule. With five runs, P95 is effectively the maximum
sample and should be treated as descriptive, not a stable tail estimate.

| Condition | E2E P50 / P95 (ms) | Parse P50 / P95 (ms) | Validation P50 / P95 (ms) | Persistence P50 / P95 (ms) | Throughput P50 / P95 (rows/s) | Peak RSS P50 / P95 (bytes) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Worker, quiet (n=5) | 11,880 / 12,808 | 213 / 251 | 7,870 / 8,866 | 3,473 / 3,547 | 8,417 / 8,469 | 363,237,376 / 372,330,496 |
| Worker, active harness (n=5) | 12,526 / 12,818 | 244 / 264 | 8,566 / 8,725 | 3,161 / 3,348 | 7,983 / 8,363 | 377,704,448 / 381,317,120 |
| No worker, quiet (n=5) | 11,018 / 11,210 | 355 / 378 | 7,375 / 7,408 | 2,885 / 3,058 | 9,075 / 9,182 | 379,199,488 / 383,905,792 |
| No worker, active harness (n=5) | 10,283 / 10,398 | 363 / 372 | 7,336 / 7,385 | 2,125 / 2,266 | 9,725 / 9,964 | 378,589,184 / 379,887,616 |

The worker reduced measured parse time by about 0.14 seconds, but total time
was 0.86 seconds slower in the quiet comparison and 2.24 seconds slower in
the active comparison at P50. Its measured validation phase was slower by
about 0.50 seconds quiet and 1.23 seconds active. The data therefore does
**not** show an end-to-end speedup for the worker in this direct A/B. RSS was
about 16–21 MB lower in the quiet worker runs, but about the same in active
runs. This is a measurable memory trade-off, not a performance certification.

The active harness toggled between two destinations and entered a search term
until each import completed. It is a widget harness, not real application
navigation or a production search screen. The median of run-level UI-response
P50/P95 values was 20.2 / 36.6 ms for Worker (174–176 input samples per run)
and 951.8 / 2,462.5 ms for No worker (3 samples per run). These are medians
of five per-run percentiles, not percentiles recomputed from a pooled raw
latency distribution. Frame timing sample counts were 515–529 for Worker and
10 for No worker in active mode; quiet-mode frame counts were only 0–2 per
run. Quiet frame values and the No-worker active tail are too sparsely sampled
to certify UI or raster tails. See raw per-run counts and values in the JSON
artifact.

Active-mode UI and frame summaries below are medians across the five per-run
P50 values and separately across the five per-run P95 values (n=5 runs). The underlying frame
sample counts per run are stated above.

| Condition | UI input P50 / P95 (ms) | UI frame P50 / P95 (ms) | Raster frame P50 / P95 (ms) |
| --- | ---: | ---: | ---: |
| Worker, active harness | 20.208 / 36.612 | 1.821 / 4.749 | 1.680 / 3.063 |
| No worker, active harness | 951.796 / 2,462.543 | 0.935 / 2.440 | 2.190 / 3.625 |

Each end-to-end, parse, validation, persistence, throughput, and peak RSS
sample count is five per matrix row. UI response has 174–176 samples per
Worker active run and three per No-worker active run. Frame timing sample
counts are 515–529 and 10 per active run respectively. The 0–2 quiet frame
samples per run are not enough for useful quiet frame percentiles.

## What the data says about the bottleneck

In these direct runs, `validationDuration` remains the largest measured phase:
about 62–68% of end-to-end time. It includes schema validation, normalization,
and duplicate tracking; the test does not time those separately. Parse time is
under 0.4 seconds here. Worker time is slower overall despite its faster parse,
so the added isolate path has not paid for itself on this workload. The test
does not separately time message transfer, persistence wait, duplicate checks,
progress delivery, or ObjectBox commit. No CPU timeline, Dart heap profile, or
allocation profile was captured. These missing measurements prevent a claim
about which sub-operation inside validation or transfer causes the worker
overhead; further engine changes should wait for that instrumentation.

Peak RSS is sampled with `ProcessInfo.currentRss` every 5 ms. It is an estimate
of process RSS, not Dart heap. The profile APK was used; no Dart heap or native
allocation breakdown is available.

## Integrity and production-path status

The device run verified 100,000 persisted records, including first, middle,
and last values. The separate persistence fault checks verified rollback of a
forced 1,000-row write failure, retry storing 1,000 rows, and preservation of
an existing row after a uniqueness conflict. These assertions passed.

The required C condition was **not run**. The engine test's direct ObjectBox
adapter does not instantiate Bookmarks/Collections repositories or execute
Guided Import Wizard. Existing code inspection confirms the Wizard chooses
`FileStreamingImportSource` only when a file path exists, the delegate and
registry support the format, and the format is registered as streaming.
Otherwise it loads bytes and uses the Legacy `ImportPlan` route. Bookmarks
and Collections delegates advertise CSV, TSV, and JSON. Preloaded bytes are
Legacy. XLSX remains full-memory/Legacy. This is code-path evidence, not a
production integration performance test.

There are no CPU/heap profiles and no staging/replay benchmark in this run.
The A/B adapter wrote directly in ObjectBox batches, so its persistence figure
does not represent production feature adapters' full costs. No comparative
result for the production Guided Wizard path is available.

## Reproduction

```bash
flutter clean
flutter build apk --profile --flavor dev \
  -t integration_test/streaming_import_performance_test.dart \
  --dart-define=FLAVOR=dev

# Confirm the actual packaged binary contains the D test before running.
unzip -p build/app/outputs/flutter-apk/app-dev-profile.apk \
  lib/arm64-v8a/libapp.so | strings | grep phase_08_d_streaming_certification

flutter drive -d R5CN219FC7T \
  --driver=test_driver/streaming_import_performance_test.dart \
  --target=integration_test/streaming_import_performance_test.dart \
  --use-application-binary=build/app/outputs/flutter-apk/app-dev-profile.apk \
  --flavor dev --dart-define=FLAVOR=dev
```

## Files and verification

- Result contract and five-run A/B: `integration_test/streaming_import_performance_test.dart`.
- Strict stale-result rejecting exporter: `test_driver/streaming_import_performance_test.dart`.
- Raw run response: the JSON linked above.
- Profile device run: passed; exporter accepted the fresh run ID and all four five-sample groups.
- `flutter analyze integration_test/streaming_import_performance_test.dart test_driver/streaming_import_performance_test.dart`: passed.
- Previously executed regression suites: document-engine streaming (11 tests), job manager (10), Bookmarks persistence adapter (6), Collections persistence adapter (5), and architecture/UI guardrails (33); all passed.
- No Phase 08-C versus production-path performance claim is made. Phase 08-D remains uncertified until the actual production Wizard path and missing stage/profile measurements are captured under the same protocol.
