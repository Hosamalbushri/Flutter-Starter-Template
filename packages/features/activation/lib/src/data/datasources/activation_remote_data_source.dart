import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/activation_dto.dart';

part 'activation_remote_data_source.g.dart';

/// Retrofit HTTP client for activation & entitlements endpoints.
@RestApi()
abstract class ActivationRemoteDataSource {
  factory ActivationRemoteDataSource(Dio dio, {String? baseUrl}) =
      _ActivationRemoteDataSource;

  @GET('/api/entitlements')
  Future<EntitlementsResponseDto> getEntitlements();

  @POST('/api/activation/redeem')
  Future<EntitlementsResponseDto> redeemLicenseKey(
    @Body() RedeemLicenseRequestDto body,
  );

  @POST('/api/activation/verify-receipt')
  Future<EntitlementsResponseDto> verifyReceipt(
    @Body() VerifyReceiptRequestDto body,
  );
}
