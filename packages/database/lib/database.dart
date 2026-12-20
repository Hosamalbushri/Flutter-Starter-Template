/// Centralized ObjectBox persistence: entity rows, generated bindings, and the
/// `ObjectBox` store wrapper.
///
/// `SyncState` from the generated ObjectBox bindings is hidden so it doesn't
/// clash with the offline-first `SyncState` from `package:rev_sync`, which is
/// the one the entities and feature code use.
library;

export 'objectbox.g.dart' hide SyncState;
export 'src/atomic_write_coordinator.dart';
export 'src/entities/activity_entity.dart';
export 'src/entities/bookmark_entity.dart';
export 'src/entities/collection_entity.dart';
export 'src/entities/company_entity.dart';
export 'src/entities/import_staged_row_entity.dart';
export 'src/entities/notification_entity.dart';
export 'src/entities/package_settings_entity.dart';
export 'src/entities/stock_comparison_row_entity.dart';
export 'src/entities/stock_count_barcode_alias_entity.dart';
export 'src/entities/stock_count_item_entity.dart';
export 'src/entities/stock_count_session_entity.dart';
export 'src/entities/sync_cursor_entity.dart';
export 'src/entities/wallet_account_entity.dart';
export 'src/entities/wallet_transaction_entity.dart';
export 'src/object_box.dart';
export 'src/objectbox_import_staging.dart';
