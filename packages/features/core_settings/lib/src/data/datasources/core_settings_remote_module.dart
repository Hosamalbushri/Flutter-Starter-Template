import 'package:injectable/injectable.dart';
import 'package:network/network.dart';

import 'core_settings_remote_data_source.dart';

/// DI module providing [CoreSettingsRemoteDataSource].
@module
abstract class CoreSettingsRemoteModule {
  /// Provides [CoreSettingsRemoteDataSource] using the authenticated [Dio].
  @lazySingleton
  CoreSettingsRemoteDataSource provideCoreSettingsRemoteDataSource(Dio dio) =>
      CoreSettingsRemoteDataSource(dio);
}
