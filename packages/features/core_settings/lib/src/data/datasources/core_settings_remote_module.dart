import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import '../../locator.dart';
import 'core_settings_remote_data_source.dart';

/// DI module providing [CoreSettingsRemoteDataSource].
@module
abstract class CoreSettingsRemoteModule {
  /// Provides [CoreSettingsRemoteDataSource] using the authenticated [Dio] when
  /// backend networking is registered, or a fallback [Dio] in local-only mode.
  @lazySingleton
  CoreSettingsRemoteDataSource provideCoreSettingsRemoteDataSource() =>
      CoreSettingsRemoteDataSource(
        getIt.isRegistered<Dio>() ? getIt<Dio>() : Dio(),
      );
}
