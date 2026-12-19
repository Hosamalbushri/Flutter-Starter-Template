// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _i687;

import 'package:database/database.dart' as _i252;
import 'package:feature_wallet_statements/src/data/local/wallet_statements_local_data_source.dart'
    as _i29;
import 'package:feature_wallet_statements/src/data/repositories/wallet_statements_repository_impl.dart'
    as _i265;
import 'package:feature_wallet_statements/src/domain/repositories/wallet_statements_repository.dart'
    as _i729;
import 'package:feature_wallet_statements/src/domain/usecases/add_manual_transaction_usecase.dart'
    as _i779;
import 'package:feature_wallet_statements/src/domain/usecases/clear_wallet_ledger_usecase.dart'
    as _i85;
import 'package:feature_wallet_statements/src/domain/usecases/export_account_statement_usecase.dart'
    as _i813;
import 'package:feature_wallet_statements/src/domain/usecases/import_wallet_files_usecase.dart'
    as _i479;
import 'package:feature_wallet_statements/src/domain/usecases/list_wallet_statements_usecase.dart'
    as _i582;
import 'package:feature_wallet_statements/src/domain/usecases/reassign_transaction_usecase.dart'
    as _i203;
import 'package:feature_wallet_statements/src/presentation/bloc/wallet_statements_bloc.dart'
    as _i518;
import 'package:injectable/injectable.dart' as _i526;

class FeatureWalletStatementsPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.factory<_i813.ExportAccountStatementUseCase>(
      () => const _i813.ExportAccountStatementUseCase(),
    );
    gh.lazySingleton<_i29.WalletStatementsLocalDataSource>(
      () => _i29.ObjectBoxWalletStatementsDataSource(gh<_i252.Store>()),
    );
    gh.lazySingleton<_i729.WalletStatementsRepository>(
      () => _i265.WalletStatementsRepositoryImpl(
        gh<_i29.WalletStatementsLocalDataSource>(),
        gh<_i252.AtomicWriteCoordinator>(),
      ),
    );
    gh.factory<_i779.AddManualTransactionUseCase>(
      () => _i779.AddManualTransactionUseCase(
        gh<_i729.WalletStatementsRepository>(),
      ),
    );
    gh.factory<_i85.ClearWalletLedgerUseCase>(
      () =>
          _i85.ClearWalletLedgerUseCase(gh<_i729.WalletStatementsRepository>()),
    );
    gh.factory<_i479.ImportWalletFilesUseCase>(
      () => _i479.ImportWalletFilesUseCase(
        gh<_i729.WalletStatementsRepository>(),
      ),
    );
    gh.factory<_i582.ListWalletStatementsUseCase>(
      () => _i582.ListWalletStatementsUseCase(
        gh<_i729.WalletStatementsRepository>(),
      ),
    );
    gh.factory<_i203.ReassignTransactionUseCase>(
      () => _i203.ReassignTransactionUseCase(
        gh<_i729.WalletStatementsRepository>(),
      ),
    );
    gh.factory<_i518.WalletStatementsBloc>(
      () => _i518.WalletStatementsBloc(
        gh<_i582.ListWalletStatementsUseCase>(),
        gh<_i479.ImportWalletFilesUseCase>(),
        gh<_i85.ClearWalletLedgerUseCase>(),
        gh<_i813.ExportAccountStatementUseCase>(),
        gh<_i779.AddManualTransactionUseCase>(),
        gh<_i203.ReassignTransactionUseCase>(),
      ),
    );
  }
}
