// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _i687;

import 'package:feature_activation/src/data/datasources/activation_local_data_source.dart'
    as _i430;
import 'package:feature_activation/src/data/datasources/activation_remote_data_source.dart'
    as _i836;
import 'package:feature_activation/src/data/datasources/activation_remote_module.dart'
    as _i115;
import 'package:feature_activation/src/data/repositories/activation_repository_impl.dart'
    as _i428;
import 'package:feature_activation/src/domain/repositories/activation_repository.dart'
    as _i889;
import 'package:feature_activation/src/domain/usecases/get_entitlements.dart'
    as _i525;
import 'package:feature_activation/src/domain/usecases/redeem_license_key.dart'
    as _i523;
import 'package:feature_activation/src/presentation/bloc/activation_cubit.dart'
    as _i389;
import 'package:feature_activation/src/presentation/live_entitlements_reader.dart'
    as _i822;
import 'package:injectable/injectable.dart' as _i526;
import 'package:network/network.dart' as _i372;
import 'package:shared_contracts/shared_contracts.dart' as _i856;
import 'package:storage/storage.dart' as _i431;

class FeatureActivationPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    final activationRemoteModule = _$ActivationRemoteModule();
    gh.lazySingleton<_i430.ActivationLocalDataSource>(
      () => _i430.ActivationLocalDataSource(gh<_i431.FlutterSecureStorage>()),
    );
    gh.lazySingleton<_i836.ActivationRemoteDataSource>(
      () => activationRemoteModule.provideActivationRemoteDataSource(
        gh<_i372.Dio>(),
      ),
    );
    gh.lazySingleton<_i889.ActivationRepository>(
      () => _i428.ActivationRepositoryImpl(
        gh<_i836.ActivationRemoteDataSource>(),
        gh<_i430.ActivationLocalDataSource>(),
      ),
    );
    gh.factory<_i525.GetEntitlementsUseCase>(
      () => _i525.GetEntitlementsUseCase(gh<_i889.ActivationRepository>()),
    );
    gh.factory<_i523.RedeemLicenseKeyUseCase>(
      () => _i523.RedeemLicenseKeyUseCase(gh<_i889.ActivationRepository>()),
    );
    gh.lazySingleton<_i856.EntitlementsReader>(
      () => _i822.LiveEntitlementsReader(
        gh<_i525.GetEntitlementsUseCase>(),
        gh<_i889.ActivationRepository>(),
        gh<_i431.AuthTokenStore>(),
      ),
    );
    gh.factory<_i389.ActivationCubit>(
      () => _i389.ActivationCubit(
        gh<_i525.GetEntitlementsUseCase>(),
        gh<_i523.RedeemLicenseKeyUseCase>(),
        gh<_i856.EntitlementsReader>(),
      ),
    );
  }
}

class _$ActivationRemoteModule extends _i115.ActivationRemoteModule {}
