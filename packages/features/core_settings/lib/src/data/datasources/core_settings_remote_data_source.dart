import 'package:network/network.dart';

import '../models/company_dto.dart';
import '../models/company_request.dart';

part 'core_settings_remote_data_source.g.dart';

/// Retrofit REST client for syncing companies and currencies.
@RestApi()
abstract class CoreSettingsRemoteDataSource {
  /// Creates a [CoreSettingsRemoteDataSource].
  factory CoreSettingsRemoteDataSource(Dio dio, {String baseUrl}) =
      _CoreSettingsRemoteDataSource;

  @GET('/api/companies')
  Future<List<CompanyDto>> list({@Query('since') int? since});

  @POST('/api/companies')
  Future<CompanyDto> create(@Body() CompanyRequest body);

  @PUT('/api/companies/{id}')
  Future<CompanyDto> update(
    @Path('id') String id,
    @Body() CompanyRequest body,
    @Header('X-Expected-Rev') int? expectedRev,
  );

  @DELETE('/api/companies/{id}')
  Future<void> delete(
    @Path('id') String id,
    @Header('X-Expected-Rev') int? expectedRev,
  );
}
