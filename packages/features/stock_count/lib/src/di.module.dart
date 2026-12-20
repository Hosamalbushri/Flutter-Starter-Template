// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _i687;

import 'package:database/database.dart' as _i252;
import 'package:feature_stock_count/src/data/datasources/stock_count_remote_data_source.dart'
    as _i153;
import 'package:feature_stock_count/src/data/datasources/stock_count_remote_module.dart'
    as _i388;
import 'package:feature_stock_count/src/data/local/stock_count_local_data_source.dart'
    as _i306;
import 'package:feature_stock_count/src/data/repositories/stock_count_repository_impl.dart'
    as _i714;
import 'package:feature_stock_count/src/data/sync/stock_count_sync_service.dart'
    as _i340;
import 'package:feature_stock_count/src/domain/repositories/stock_count_repository.dart'
    as _i368;
import 'package:feature_stock_count/src/domain/services/stock_count_import_delegate.dart'
    as _i510;
import 'package:feature_stock_count/src/domain/services/stock_count_sync_controller.dart'
    as _i86;
import 'package:feature_stock_count/src/domain/usecases/apply_batch_counts.dart'
    as _i487;
import 'package:feature_stock_count/src/domain/usecases/compare_stock_sessions.dart'
    as _i392;
import 'package:feature_stock_count/src/domain/usecases/create_session_from_comparison.dart'
    as _i592;
import 'package:feature_stock_count/src/domain/usecases/create_stock_session.dart'
    as _i94;
import 'package:feature_stock_count/src/domain/usecases/delete_stock_session.dart'
    as _i968;
import 'package:feature_stock_count/src/domain/usecases/finalize_stock_session.dart'
    as _i419;
import 'package:feature_stock_count/src/domain/usecases/get_stock_session.dart'
    as _i992;
import 'package:feature_stock_count/src/domain/usecases/link_barcode_to_item.dart'
    as _i1067;
import 'package:feature_stock_count/src/domain/usecases/list_session_items.dart'
    as _i176;
import 'package:feature_stock_count/src/domain/usecases/list_stock_sessions.dart'
    as _i952;
import 'package:feature_stock_count/src/domain/usecases/merge_stock_sessions.dart'
    as _i885;
import 'package:feature_stock_count/src/domain/usecases/record_item_count.dart'
    as _i948;
import 'package:feature_stock_count/src/domain/usecases/upsert_stock_item.dart'
    as _i300;
import 'package:feature_stock_count/src/presentation/bloc/stock_comparison/stock_comparison_cubit.dart'
    as _i436;
import 'package:feature_stock_count/src/presentation/bloc/stock_count_detail/stock_count_detail_bloc.dart'
    as _i222;
import 'package:feature_stock_count/src/presentation/bloc/stock_sessions/stock_sessions_bloc.dart'
    as _i391;
import 'package:injectable/injectable.dart' as _i526;
import 'package:network/network.dart' as _i372;
import 'package:rev_sync/rev_sync.dart' as _i520;
import 'package:uuid/uuid.dart' as _i706;

class FeatureStockCountPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    final stockCountRemoteModule = _$StockCountRemoteModule();
    gh.lazySingleton<_i306.StockCountLocalDataSource>(
      () => _i306.ObjectBoxStockCountDataSource(gh<_i252.Store>()),
    );
    gh.lazySingleton<_i153.StockCountRemoteDataSource>(
      () => stockCountRemoteModule.provideStockCountRemoteDataSource(
        gh<_i372.Dio>(),
      ),
    );
    gh.lazySingleton<_i368.StockCountRepository>(
      () => _i714.StockCountRepositoryImpl(
        gh<_i306.StockCountLocalDataSource>(),
        gh<_i252.AtomicWriteCoordinator>(),
        gh<_i706.Uuid>(),
      ),
    );
    gh.lazySingleton<_i86.StockCountSyncController>(
      () => _i340.StockCountSyncService(
        gh<_i306.StockCountLocalDataSource>(),
        gh<_i153.StockCountRemoteDataSource>(),
        gh<_i520.ConnectivitySource>(),
        gh<_i520.SyncCursorStore>(),
      ),
    );
    gh.factory<_i487.ApplyBatchCountsUseCase>(
      () => _i487.ApplyBatchCountsUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i392.CompareStockSessionsUseCase>(
      () => _i392.CompareStockSessionsUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i592.CreateSessionFromComparisonUseCase>(
      () => _i592.CreateSessionFromComparisonUseCase(
        gh<_i368.StockCountRepository>(),
      ),
    );
    gh.factory<_i94.CreateStockSessionUseCase>(
      () => _i94.CreateStockSessionUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i968.DeleteStockSessionUseCase>(
      () => _i968.DeleteStockSessionUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i419.FinalizeStockSessionUseCase>(
      () => _i419.FinalizeStockSessionUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i992.GetStockSessionUseCase>(
      () => _i992.GetStockSessionUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i1067.LinkBarcodeToItemUseCase>(
      () => _i1067.LinkBarcodeToItemUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i176.ListSessionItemsUseCase>(
      () => _i176.ListSessionItemsUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i176.ListSessionItemsPageUseCase>(
      () => _i176.ListSessionItemsPageUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i952.ListStockSessionsUseCase>(
      () => _i952.ListStockSessionsUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i885.MergeStockSessionsUseCase>(
      () => _i885.MergeStockSessionsUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i948.RecordItemCountUseCase>(
      () => _i948.RecordItemCountUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i948.SetItemCountedQtyUseCase>(
      () => _i948.SetItemCountedQtyUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i300.UpsertStockItemUseCase>(
      () => _i300.UpsertStockItemUseCase(gh<_i368.StockCountRepository>()),
    );
    gh.lazySingleton<_i510.StockCountImportDelegate>(
      () => _i510.StockCountImportDelegate(gh<_i368.StockCountRepository>()),
    );
    gh.factory<_i391.StockSessionsBloc>(
      () => _i391.StockSessionsBloc(
        gh<_i952.ListStockSessionsUseCase>(),
        gh<_i94.CreateStockSessionUseCase>(),
        gh<_i968.DeleteStockSessionUseCase>(),
        gh<_i885.MergeStockSessionsUseCase>(),
        gh<_i86.StockCountSyncController>(),
      ),
    );
    gh.factory<_i436.StockComparisonCubit>(
      () => _i436.StockComparisonCubit(
        gh<_i392.CompareStockSessionsUseCase>(),
        gh<_i948.SetItemCountedQtyUseCase>(),
        gh<_i592.CreateSessionFromComparisonUseCase>(),
      ),
    );
    gh.factory<_i222.StockCountDetailBloc>(
      () => _i222.StockCountDetailBloc(
        gh<_i992.GetStockSessionUseCase>(),
        gh<_i176.ListSessionItemsPageUseCase>(),
        gh<_i176.ListSessionItemsUseCase>(),
        gh<_i948.RecordItemCountUseCase>(),
        gh<_i948.SetItemCountedQtyUseCase>(),
        gh<_i487.ApplyBatchCountsUseCase>(),
        gh<_i300.UpsertStockItemUseCase>(),
        gh<_i1067.LinkBarcodeToItemUseCase>(),
        gh<_i419.FinalizeStockSessionUseCase>(),
      ),
    );
  }
}

class _$StockCountRemoteModule extends _i388.StockCountRemoteModule {}
