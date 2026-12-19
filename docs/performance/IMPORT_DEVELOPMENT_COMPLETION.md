# Import development completion and remaining work

Date: 2026-10-26

## Completed

- CSV and JSON imports have bounded input/record handling, strict type options,
  header and mapping validation, and unmapped-column reporting.
- CSV and top-level JSON arrays can be read through streaming adapters. CSV
  header inspection uses the same quote-aware streaming decoder as row parsing.
- The Wizard now checks the selected file size against the import definition
  before materializing a buffered file in memory. It rejects the selection if
  the picker cannot provide a size safely. This protects the legacy XLSX path
  from reading an oversized workbook before the configured size limit runs.
- The Guided Import Wizard can hand path-backed CSV, JSON array, and XLSX
  imports to the streaming pipeline. XLSX worksheets are parsed from expanded
  ZIP parts with capped archive size, shared-string count, and shared-string
  characters; legacy `.xls` remains buffered.
- Whole-file atomic persistence uses ObjectBox staging rows keyed by import job
  ID. Rows are staged in bounded transactions, replayed in one final
  transaction, and removed in that same transaction. Startup clears abandoned
  staging rows left by interrupted jobs.
- Streaming persistence adapters for Bookmarks and Collections preserve
  original values and remove newly created rows when a chunk fails. Rollback
  failures are surfaced to the caller.
- Device integrity/performance evidence was recovered and recorded in
  [Phase 08-D1](PHASE_08_D1_PERFORMANCE_EVIDENCE_RECOVERY.md), including the
  immutable raw JSON sample. The A/B measured worker median end-to-end time at
  11.88 s versus 11.02 s without the worker (quiet mode), and 12.53 s versus
  10.28 s during the active harness. The worker is not certified as an overall
  speed improvement. UI responsiveness improved substantially in the active
  harness, but the control had only three input latency samples per run.
- A widget regression test covers quoted CSV header display in the wizard.

## Remaining technical work

### Performance certification

The recovered Phase 08-D1 run measures a direct engine A/B, not the production
Bookmarks/Collections Wizard path. It does not isolate CPU/heap allocation,
message-transfer cost, feature adapter work, or transaction replay. Before
claiming production performance gains, capture those profiles and run a
same-device production-path comparison with sufficient input samples and a
fresh result artifact.

## Verification performed

- Document-engine XLSX and streaming import tests passed after enabling the
  streaming XLSX reader (22 tests in the targeted run).
- On the attached Samsung SM-G986U, the `dev` profile integration passed for
  both the 100,000-row ObjectBox import and the dedicated staging test. Staging
  remained invisible before promotion; successful promotion applied rows and
  cleared staging; an injected promotion failure rolled back feature writes
  while preserving staged rows. A clean Flutter rebuild was needed to resolve
  a stale Dart snapshot mismatch in the local build output.
- Host ObjectBox tests still cannot load `libobjectbox.so` in this environment,
  and feature adapter host tests hit a Dart VM FFI compiler crash; the native
  ObjectBox path is covered by the device runs above.

- Device: Samsung SM-G986U, Android 13 / API 33; 100,000-row integrity and
  fault/retry/conflict assertions passed. Raw results and caveats are in the
  linked Phase 08-D1 report.
- The streaming engine package suite passed 113 tests after the streaming
  header inspection changes.
- The import reliability device integration passed after those changes.
- The Guided Import Wizard quoted-header widget test passed, and targeted
  `flutter analyze` reported no issues.
- The new wizard widget regression test should be run with the document-center
  package suite as part of the normal full regression run.
