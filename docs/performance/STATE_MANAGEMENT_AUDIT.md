# State Management Audit

## Actual architecture

- State management: `flutter_bloc` with 15 BLoC/Cubit source files.
- Concurrency: 29 explicit `bloc_concurrency` transformers (`droppable` for duplicate submissions/loads, `sequential` for ordered mutations).
- Equality: Freezed immutable states for the larger feature states; explicit immutable value states elsewhere.
- Dependency injection: GetIt + Injectable, with generated `*.module.dart` registration files.
- Shared application state: singleton `ThemeBloc`, `AuthBloc`, and `NotificationsBloc`; screen-scoped feature blocs are created by `BlocProvider` and closed with their routes.

## Proven findings

### Independent Home reads were serialized

`HomeBloc` awaited bookmark statistics and only then started collections. Both readers are independent local/offline-first projections. The critical path therefore added their latencies.

Resolution: start both futures together, publish bookmark data as soon as it resolves, then merge the already-running collections result. A Completer-based regression test proves both calls start before either completes.

### Home retained stale state after collection mutations

The indexed shell correctly retained `HomeBloc`, but collection forms did not publish the existing shared activity signal. The E2E suite itself documented that Home stayed stale after collection creation.

Resolution: `HomeScreen` owns one `ActivityNotifier` subscription for its lifetime and reloads through the existing droppable event. Collection form/detail success paths publish that event. The subscription and bloc are both disposed with the screen.

### Collections grid rebuilt for sync-status-only changes

The list body does not render `syncStatus`, yet its broad `BlocBuilder` rebuilt for every sync status emission.

Resolution: `buildWhen` now limits rebuilds to loading, item, and failure changes.

### Duplicate notifications load scheduling

`AppShell` already loads the singleton feed at startup and refreshes it when the notifications tab is tapped. `NotificationsScreen.build` scheduled another load on route construction.

Resolution: the screen now only exposes the singleton via `BlocProvider.value`; AppShell remains the single loading-policy owner.

## Checked and retained

- Search analytics is debounced and disposed.
- Font-catalog requests use generation tokens to ignore stale results and guard `isClosed`.
- Text, scroll, and focus controllers found in shared/feature UI have explicit disposal paths.
- Form submissions use busy-state checks or `droppable` transformers, preventing duplicate mutations.
- No state-management library migration is justified.

