// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _i687;

import 'package:core_settings/core_settings.dart' as _i818;
import 'package:database/database.dart' as _i252;
import 'package:feature_core_settings/src/data/datasources/core_settings_remote_data_source.dart'
    as _i635;
import 'package:feature_core_settings/src/data/datasources/core_settings_remote_module.dart'
    as _i494;
import 'package:feature_core_settings/src/data/local/company_local_data_source.dart'
    as _i66;
import 'package:feature_core_settings/src/data/local/package_settings_local_data_source.dart'
    as _i232;
import 'package:feature_core_settings/src/data/sync/core_settings_sync_service.dart'
    as _i454;
import 'package:feature_core_settings/src/domain/services/core_settings_sync_controller.dart'
    as _i467;
import 'package:feature_core_settings/src/domain/usecases/company_usecases.dart'
    as _i628;
import 'package:feature_core_settings/src/domain/usecases/package_settings_usecases.dart'
    as _i972;
import 'package:feature_core_settings/src/presentation/bloc/companies_cubit.dart'
    as _i793;
import 'package:feature_core_settings/src/presentation/bloc/core_settings_cubit.dart'
    as _i810;
import 'package:feature_core_settings/src/presentation/bloc/package_settings_cubit.dart'
    as _i20;
import 'package:injectable/injectable.dart' as _i526;
import 'package:network/network.dart' as _i372;
import 'package:rev_sync/rev_sync.dart' as _i520;

class FeatureCoreSettingsPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    final coreSettingsRemoteModule = _$CoreSettingsRemoteModule();
    gh.factory<_i810.CoreSettingsCubit>(() => _i810.CoreSettingsCubit());
    gh.factory<_i972.ListPackageSectionsUseCase>(
      () => _i972.ListPackageSectionsUseCase(
        gh<_i818.PackageSettingsRepository>(),
      ),
    );
    gh.factory<_i972.GetRawPackageSettingsUseCase>(
      () => _i972.GetRawPackageSettingsUseCase(
        gh<_i818.PackageSettingsRepository>(),
      ),
    );
    gh.factory<_i972.SaveRawPackageSettingsUseCase>(
      () => _i972.SaveRawPackageSettingsUseCase(
        gh<_i818.PackageSettingsRepository>(),
      ),
    );
    gh.factory<_i972.ResetRawPackageSettingsUseCase>(
      () => _i972.ResetRawPackageSettingsUseCase(
        gh<_i818.PackageSettingsRepository>(),
      ),
    );
    gh.factory<_i20.PackageSettingsCubit>(
      () => _i20.PackageSettingsCubit(
        gh<_i972.ListPackageSectionsUseCase>(),
        gh<_i972.GetRawPackageSettingsUseCase>(),
        gh<_i972.SaveRawPackageSettingsUseCase>(),
        gh<_i972.ResetRawPackageSettingsUseCase>(),
      ),
    );
    gh.factory<_i628.ListCompaniesUseCase>(
      () => _i628.ListCompaniesUseCase(gh<_i818.CompanySettingsRepository>()),
    );
    gh.factory<_i628.GetActiveCompanyUseCase>(
      () =>
          _i628.GetActiveCompanyUseCase(gh<_i818.CompanySettingsRepository>()),
    );
    gh.factory<_i628.CreateCompanyUseCase>(
      () => _i628.CreateCompanyUseCase(gh<_i818.CompanySettingsRepository>()),
    );
    gh.factory<_i628.SetActiveCompanyUseCase>(
      () =>
          _i628.SetActiveCompanyUseCase(gh<_i818.CompanySettingsRepository>()),
    );
    gh.factory<_i628.AddCompanyCurrencyUseCase>(
      () => _i628.AddCompanyCurrencyUseCase(
        gh<_i818.CompanySettingsRepository>(),
      ),
    );
    gh.factory<_i628.SetDefaultCurrencyUseCase>(
      () => _i628.SetDefaultCurrencyUseCase(
        gh<_i818.CompanySettingsRepository>(),
      ),
    );
    gh.factory<_i793.CompaniesCubit>(
      () => _i793.CompaniesCubit(
        gh<_i628.ListCompaniesUseCase>(),
        gh<_i628.GetActiveCompanyUseCase>(),
        gh<_i628.CreateCompanyUseCase>(),
        gh<_i628.SetActiveCompanyUseCase>(),
        gh<_i628.AddCompanyCurrencyUseCase>(),
        gh<_i628.SetDefaultCurrencyUseCase>(),
      ),
    );
    gh.lazySingleton<_i66.CompanyLocalDataSource>(
      () => _i66.ObjectBoxCompanyDataSource(gh<_i252.Store>()),
    );
    gh.lazySingleton<_i635.CoreSettingsRemoteDataSource>(
      () => coreSettingsRemoteModule.provideCoreSettingsRemoteDataSource(
        gh<_i372.Dio>(),
      ),
    );
    gh.lazySingleton<_i232.PackageSettingsLocalDataSource>(
      () => _i232.ObjectBoxPackageSettingsDataSource(gh<_i252.Store>()),
    );
    gh.lazySingleton<_i467.CoreSettingsSyncController>(
      () => _i454.CoreSettingsSyncService(
        gh<_i66.CompanyLocalDataSource>(),
        gh<_i232.PackageSettingsLocalDataSource>(),
        gh<_i818.PackageSettingsRepository>(),
        gh<_i635.CoreSettingsRemoteDataSource>(),
        gh<_i520.ConnectivitySource>(),
        gh<_i520.SyncCursorStore>(),
      ),
    );
  }
}

class _$CoreSettingsRemoteModule extends _i494.CoreSettingsRemoteModule {}
