import 'package:injectable/injectable.dart';
import 'package:network/network.dart';

import 'activation_remote_data_source.dart';

/// Provides [ActivationRemoteDataSource] using the app-wide authenticated [Dio].
///
/// The shared `Dio` instance (with auth interceptor) is injected by the
/// `NetworkPackageModule`; this `@module` wires it into the feature's DI graph.
@module
abstract class ActivationRemoteModule {
  @lazySingleton
  ActivationRemoteDataSource provideActivationRemoteDataSource(Dio dio) =>
      ActivationRemoteDataSource(dio);
}
