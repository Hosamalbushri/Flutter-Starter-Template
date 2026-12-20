# Data Fetching Audit

## Actual data path

`UI → BLoC/Cubit → UseCase → Repository → local ObjectBox/Drift and remote Retrofit/Dio`

- Four feature repository implementations, four remote data sources, and four local data sources were inspected.
- Dio instances are lazy singletons. Auth refresh and retry share the same configured clients rather than creating a client per request.
- Bookmarks, collections, and notifications are offline-first: local reads return first and synchronization runs in the background.
- Sync controllers expose status streams; list blocs reload through local-only use cases after sync to avoid refresh loops.
- CSV/XLSX parsing already uses `Isolate.run`; large document work was not moved back to the UI isolate.

## Proven finding: synchronous ObjectBox work behind async signatures

The ObjectBox local data sources declared `Future` methods but called `Query.find()`/`findFirst()` and synchronous puts/removes inside them. Dart `async` does not move synchronous work to another isolate, so large queries could block frame production.

Resolution:

- Query reads now use `findAsync()` and `findFirstAsync()`.
- Notification writes/removals and sync-cursor writes now use ObjectBox async APIs.
- Transaction-staged bookmark/collection writes remain synchronous intentionally because `AtomicWriteCoordinator` requires one atomic native transaction.
- Staged in-memory values are checked before constructing a database query.

## Consistency and request behavior

- No new cache was added. Existing local databases remain the source of offline truth.
- No public repository contract changed.
- Sync-triggering reads retain their existing invalidation policy.
- Auth requests remain `droppable`; token refresh is centralized and retry policy is bounded.
- Pagination exists for the font catalog. Bookmark/collection lists are local database views; server synchronization uses revision cursors rather than re-fetching each item.

## Not changed without evidence

- No new database indexes were added: the audit did not produce query-plan evidence for an index deficiency.
- JSON API decoding was not moved to an isolate because payload-size evidence was unavailable.
- No sensitive-data cache or TTL policy was introduced.

