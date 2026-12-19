# Phase 07 Performance Baseline

Date: 2026-10-23  
Repository commit: `f256b0c1efffea061706c173453d25c78fe9b7fc`  
Flutter: 3.44.4 stable; Dart 3.12.2; DevTools 2.57.0  
Host: Kali GNU/Linux Rolling 7.1.5, x64  
Profile device: Samsung SM-G986U, Android 13/API 33, arm64

## Measurement rules

- Debug-mode timings are not presented as device-performance results.
- The repeatable Home benchmark uses two controlled 80 ms readers. It measures orchestration overhead and critical-path composition, not network or database speed.
- The physical-device Profile run uses `integration_test/runtime_performance_test.dart` and reports `FrameTiming` summaries without arbitrary pass/fail budgets.
- No memory number is reported unless VM/DevTools telemetry is actually captured.

## Before-change measurements

| Scenario | Samples | Result |
| --- | ---: | ---: |
| Home load, two independent 80 ms readers | 2 valid runs | 191,288 µs; 186,838 µs |
| Home load median | 2 | 189,063 µs |

The original Home handler awaited bookmark statistics before invoking the collections reader, so the measured critical path was approximately the sum of both delays.

## Environment limitations

- A physical Android device is available and is used for Profile verification.
- DevTools heap snapshots and allocation/leak diffing were not automated by the existing repository. No fabricated memory figures are included.
- Firebase Performance already records production HTTP duration/status through `PerformanceInterceptor`; its remote console data is not accessible from this local run.
- ObjectBox Linux tests require the repository's pinned native-runtime helper (`tool/test_objectbox.sh`). A plain `flutter test` cannot load `libobjectbox.so` on this host.

## Reproduction

```sh
cd packages/features/home
flutter test test/performance/home_load_benchmark_test.dart --reporter expanded

flutter drive --profile \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/runtime_performance_test.dart \
  -d <device-id>
```

