# Phase 08-B — Import Reliability, Streaming & Data Integrity Certification

Date: 2026-10-23

## Environment and method

- Real device: Samsung SM-G986U, Android 13 (API 33), arm64.
- Flutter 3.44.4 stable, Dart 3.12.2, DevTools 2.57.0.
- Device run: `flutter drive --profile --no-dds --flavor dev`.
- Device database: a temporary real ObjectBox store, deleted after the run.
- Dataset: 100,000 unique CSV rows, 4,466,683 encoded bytes, alternating Arabic and English titles.
- Memory: process RSS sampled every 5ms. RSS is a process-level approximation, not a Dart heap allocation profile.
- UI response: navigation tap followed by a rendered pump, interleaved with search text entry while parsing, validation, and ObjectBox persistence were running.

## Measured results

### Real device, Profile Mode

| Metric | Result |
| --- | ---: |
| Rows parsed, validated, and stored | 100,000 |
| Parse + validation | 1,345ms |
| Persistence staging + commit | 816ms |
| ObjectBox commit only | 634ms |
| ObjectBox commit throughput | 157,557 rows/s |
| Rows verified in ObjectBox | 100,000 |
| Peak RSS | 430,592,000 bytes (410.6 MiB) |
| RSS increase during test | 142,503,936 bytes (135.9 MiB) |
| UI response samples | 29 |
| UI response P50 | 21.523ms |
| UI response P95 | 48.416ms |

The 100,000-row end-to-end device test passed. UI input remained operable, but P95 exceeded a 16.7ms frame budget and the 135.9 MiB RSS increase is material. This is not a streaming implementation.

An immediately preceding Profile run produced 1,289ms parse+validation, 815ms persistence, 665ms ObjectBox commit, 20.387ms UI P50, 34.578ms UI P95, and 430,645,248-byte peak RSS. The repeat confirms the row count, throughput order, and memory peak, while also showing that UI tail latency varies and must not be represented by the better run alone.

### Controlled host phase separation

The dedicated, uncontended run measured the phases independently:

| Phase | 100,000-row result |
| --- | ---: |
| CSV structural parsing | 241ms |
| Schema validation | 398ms |
| Transactional in-memory persistence adapter | 18ms |
| RSS increase | 24,326,144 bytes |

The in-memory persistence number is not presented as database throughput. The real ObjectBox number is the device result above.

### Before/after availability

- Before the fixes, the existing combined CSV parse+validation benchmark measured 717ms for 100,000 rows on the same host.
- After the fixes, a dedicated combined run measured 666ms.
- These are single-run observations without repeated-sample distributions, so the 51ms difference is not claimed as a statistically established improvement.
- No comparable pre-fix ObjectBox, UI-response, or peak-memory baseline existed. Those metrics are reported as an after-only baseline.

## Proven defects and fixes

1. `ImportJobManager.cancelJob` published `cancelled` before the active delegate returned. It now only requests cooperative cancellation; terminal cancellation is emitted after the in-flight operation has stopped safely.
2. A delegate that ignored the token could return success after cancellation. The manager now checks the token again after the delegate returns.
3. The manager retained both encoded payload and validated plan. Encoded bytes are released after plan creation; payload and plan are released after successful completion and on disposal.
4. A cancelled write lost its reusable plan after parsing, which could make retry impossible. The current job is refreshed after plan generation and the retry test now cancels during writing and successfully imports all rows afterward.
5. `failureReason` could not actually be cleared by `copyWith`; retry now clears it explicitly.
6. Import sheets hid loading state immediately on cancel. They now wait for the underlying import/rollback result before leaving the busy state.
7. Document Center and the feature sheets retained file bytes and plans after a successful commit. Successful completion now releases these references.
8. `isImportable=false` was presentation metadata only. Resolution and validation now reject computed/internal columns, including explicit forged mappings.
9. `isUnique` was metadata only. Exact duplicate values inside an input are now rejected. Feature-specific normalization remains in each feature so URL path case is not corrupted by generic validation.
10. Job IDs could collide for same-dataset, same-size jobs created in one millisecond. A manager-local sequence now guarantees uniqueness.

## Transactions, retry, upsert, and relationships

- Generic persistence opens one transaction, writes chunks, commits once, and rolls back on cancellation, exceptions, and partial-chunk acknowledgements.
- ObjectBox and Drift atomic coordinators stage feature writes and commit in one native transaction. Nested bookmark/collection relationship updates join the same atomic unit.
- A forced failure after earlier chunks was verified to leave zero committed rows; retry then committed 250 unique rows with no duplicates.
- Bookmarks use canonical URL matching for feature-level duplicate handling. Collections use normalized names. ObjectBox also enforces unique entity UUIDs.
- `DuplicatePolicy.skip` and `update` are idempotent for the tested feature flows. `DuplicatePolicy.create` intentionally permits a new semantic record and therefore should not be treated as idempotent.
- Collection name and canonical bookmark URL uniqueness are enforced in feature logic, not as database unique indexes. Concurrent writers outside the atomic coordinator remain a residual risk.

## Format and language coverage

- CSV: 1k, 10k, 50k, and 100k; Arabic and English; BOM/delimiter/quoted multiline coverage; malformed UTF-8 and duplicate headers rejected.
- JSON: 1k, 10k, and 50k; Arabic and English; malformed syntax rejected.
- XLSX: 1k and 5k; Arabic and English round-trip; corrupted workbook and duplicate headers rejected.
- The real 100,000-row database certification used CSV. A 100,000-row real-database run was not repeated for JSON and XLSX.

## Regression results

- `document_engine`: 97 tests passed.
- Bookmarks import/use-case/widget group: 19 tests passed.
- Collections import/use-case/widget group: 16 tests passed.
- Real-device Profile integration: passed; 100,000 rows verified in ObjectBox.
- Targeted static analysis with fatal infos: clean.

## Remaining gaps

1. CSV, JSON, and XLSX adapters still decode the complete document and create a complete `ImportPlan`. Isolate execution protects UI scheduling but does not reduce peak memory.
2. The delegate API accepts `List<DocumentRow>`, so true streaming requires an additive stream/chunk contract plus a transaction/staging design that preserves all-or-nothing behavior and safe retry. This was not claimed as complete.
3. Peak RSS remains high and the final device UI P95 is 48.416ms. The current implementation is usable but not certified as consistently within a 60Hz frame budget.
4. Failed or cancelled jobs retain a validated plan to make retry possible until history is cleared. Successful jobs release heavy payload/plan references. A durable on-disk retry descriptor would reduce memory further.
5. The Profile test measured navigation and search response in a deterministic harness alongside a real import. It did not authenticate into every production screen during the import.
6. No full allocation trace or post-GC retained-heap snapshot was captured; RSS must not be interpreted as proof that every allocation remains live.
7. There is no statistically robust repeated before/after distribution for end-to-end database time or memory, so no percentage improvement is claimed.

## Reproduction

```sh
cd packages/document_engine
dart test test/import_performance_test.dart -r expanded

cd ../..
flutter drive --profile --no-dds --flavor dev \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/import_reliability_performance_test.dart \
  -d R5CN219FC7T --dart-define=FLAVOR=dev
```

The device metrics are written to `build/integration_response_data.json`.
