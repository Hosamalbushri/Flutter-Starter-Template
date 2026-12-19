/// Stock Count feature: physical inventory sessions, barcode counting,
/// variance tracking, document import/export, and offline-first sync.
library;

export 'src/di.module.dart' show FeatureStockCountPackageModule;
export 'src/domain/entities/stock_count_item.dart';
export 'src/domain/entities/stock_count_session.dart';
export 'src/domain/entities/stock_count_settings.dart';
export 'src/domain/entities/stock_quantity_breakdown.dart';
export 'src/domain/services/stock_count_import_delegate.dart';
export 'src/domain/services/stock_count_sync_controller.dart';
export 'src/presentation/screens/stock_count_session_screen.dart';
export 'src/presentation/screens/stock_sessions_list_screen.dart';
export 'src/presentation/stock_count_routes.dart';
export 'src/presentation/widgets/stock_count_export_helper.dart';
