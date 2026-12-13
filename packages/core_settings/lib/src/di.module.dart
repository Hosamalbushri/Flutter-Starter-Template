// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _i687;

import 'package:config/config.dart' as _i259;
import 'package:core_settings/src/company_settings_repository.dart' as _i231;
import 'package:core_settings/src/core_settings.dart' as _i410;
import 'package:core_settings/src/package_settings_repository.dart' as _i224;
import 'package:injectable/injectable.dart' as _i526;
import 'package:storage/storage.dart' as _i431;

class CoreSettingsPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i410.CoreSettingsService>(
      () => _i410.CoreSettingsService(gh<_i259.EnvConfig>()),
    );
    gh.lazySingleton<_i224.PackageSettingsRepository>(
      () => _i224.PrefsPackageSettingsRepository(gh<_i431.SharedPreferences>()),
    );
    gh.lazySingleton<_i231.CompanySettingsRepository>(
      () => _i231.PrefsCompanySettingsRepository(gh<_i431.SharedPreferences>()),
    );
  }
}
