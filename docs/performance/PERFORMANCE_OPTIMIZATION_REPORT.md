# Phase 07 Performance Optimization Report

## Implemented outcomes

| Proven issue | Root cause | Resolution |
| --- | --- | --- |
| Home critical path serialized two independent reads | Second future was created only after the first completed | Start both reads together and retain progressive state publication |
| ObjectBox reads could block UI isolate | `async` methods called synchronous native query APIs | Use ObjectBox async query/write APIs outside atomic staged transactions |
| Home data remained stale after collection mutations | Retained shell state had no mutation signal | Subscribe Home to the existing activity channel and publish collection successes |
| Collections grid rebuilt on invisible sync status | Broad `BlocBuilder` subscription | Add a state-field `buildWhen` boundary |
| Notifications could enqueue redundant initial loads | AppShell and route widget both owned loading policy | Keep startup/tab refresh in AppShell only |
| Collection callers could not know whether a route mutated data | Form/detail popped without a result | Return `true` only on successful mutation and reload conditionally |

## Measurements

### Home orchestration micro-benchmark

| Metric | Before | After | Relative change |
| --- | ---: | ---: | ---: |
| Controlled critical-path median | 189,063 µs | 113,296 µs (two valid runs) | 40.1% lower |

The benchmark is committed at `packages/features/home/test/performance/home_load_benchmark_test.dart`. It reports observations but does not enforce a timing threshold that would make slow CI hosts flaky.

### Device Profile

See `PERFORMANCE_BASELINE.md` for device/tool versions and limitations. Frame, route, and interaction results from the Profile run are recorded there after execution. No Debug timings are represented as production performance.

## Modified production areas

- Home BLoC orchestration and Home screen activity lifecycle.
- ObjectBox bookmark, collection, notification, and sync-cursor adapters.
- Collection form/detail/list navigation and rebuild boundaries.
- Notifications route loading ownership.
- Reusable Profile-mode integration benchmark.

## Regression protection

- Added a deterministic concurrent-start test for Home readers.
- Added a repeatable Home load micro-benchmark.
- Added a Profile-mode GoRouter/navigation/keyboard/dialog frame benchmark.
- Existing feature, navigation, RTL, text-scale, shell, and architecture suites remain the primary compatibility net.

## Unresolved or unmeasured

- Automated heap allocation/leak snapshots are not present; lifecycle ownership was audited statically and through existing close/dispose tests, but no memory delta is claimed.
- Firebase Performance console request percentiles were unavailable locally.
- No database index change was made without query-plan evidence.
- The optional knowledge-graph audit tool could not run because `pnpm` is absent; no dependency was installed.

## Dependency and generated-code impact

- No dependency added or upgraded.
- No generated file edited manually.
- Public repository/use-case contracts remain unchanged.
- CLI template behavior is verified through the CLI test suite; these source changes are template-native and therefore remain in generated applications.

