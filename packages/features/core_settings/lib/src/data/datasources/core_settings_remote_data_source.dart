import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/company_dto.dart';
import '../models/company_request.dart';
import '../models/package_settings_dto.dart';
import '../models/package_settings_request.dart';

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

  @GET('/api/package-settings')
  Future<List<PackageSettingsDto>> listPackageSettings({
    @Query('since') int? since,
  });

  @POST('/api/package-settings')
  Future<PackageSettingsDto> createPackageSettings(
    @Body() PackageSettingsRequest body,
  );

  @PUT('/api/package-settings/{id}')
  Future<PackageSettingsDto> updatePackageSettings(
    @Path('id') String id,
    @Body() PackageSettingsRequest body,
    @Header('X-Expected-Rev') int? expectedRev,
  );

  @DELETE('/api/package-settings/{id}')
  Future<void> deletePackageSettings(
    @Path('id') String id,
    @Header('X-Expected-Rev') int? expectedRev,
  );
}
