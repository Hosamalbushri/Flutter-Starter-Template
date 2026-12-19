import 'package:network/network.dart';

import '../models/push_installation_id_request.dart';
import '../models/push_installation_request.dart';
import '../models/push_installation_response_dto.dart';

part 'push_remote_data_source.g.dart';

@RestApi()
abstract class PushRemoteDataSource {
  factory PushRemoteDataSource(Dio dio, {String baseUrl}) =
      _PushRemoteDataSource;

  @PUT('/api/push/installation')
  Future<PushInstallationResponseDto> registerInstallation(
    @Body() PushInstallationRequest body,
  );

  @PUT('/api/push/installation/active-account')
  Future<PushInstallationResponseDto> activateAccount(
    @Body() PushInstallationIdRequest body,
  );

  @DELETE('/api/push/installation/subscription')
  Future<void> removeSubscription(@Body() PushInstallationIdRequest body);

  @DELETE('/api/push/installation')
  Future<void> removeInstallation(@Body() PushInstallationIdRequest body);
}
