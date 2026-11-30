import 'package:architecture/architecture.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/activation.dart';
import '../../domain/repositories/activation_repository.dart';
import '../datasources/activation_local_data_source.dart';
import '../datasources/activation_remote_data_source.dart';
import '../models/activation_dto.dart';

@LazySingleton(as: ActivationRepository)
class ActivationRepositoryImpl implements ActivationRepository {
  const ActivationRepositoryImpl(
    this._remote,
    this._local,
  );

  final ActivationRemoteDataSource _remote;
  final ActivationLocalDataSource _local;

  @override
  Future<Result<EntitlementsSnapshot>> getEntitlements({
    required String userId,
  }) async {
    try {
      final dto = await _remote.getEntitlements();
      await _local.save(userId: userId, dto: dto);
      return Ok(dto.toDomain());
    } on DioException catch (error) {
      final cached = await _local.readValidCache(userId: userId);
      if (cached != null) return Ok(cached);
      return Err(_mapDioFailure(error));
    }
  }

  @override
  Future<Result<EntitlementsSnapshot>> redeemLicenseKey({
    required String userId,
    required String licenseKey,
  }) async {
    try {
      final dto = await _remote.redeemLicenseKey(
        RedeemLicenseRequestDto(licenseKey: licenseKey),
      );
      await _local.save(userId: userId, dto: dto);
      return Ok(dto.toDomain());
    } on DioException catch (error) {
      return Err(_mapDioFailure(error, isRedeem: true));
    }
  }

  @override
  Future<Result<EntitlementsSnapshot>> verifyReceipt({
    required String userId,
    required String provider,
    required String receiptToken,
  }) async {
    try {
      final dto = await _remote.verifyReceipt(
        VerifyReceiptRequestDto(
          provider: provider,
          receiptToken: receiptToken,
        ),
      );
      await _local.save(userId: userId, dto: dto);
      return Ok(dto.toDomain());
    } on DioException catch (error) {
      return Err(_mapDioFailure(error));
    }
  }

  @override
  Future<void> clearCachedEntitlements(String userId) => _local.clear(userId);

  Failure _mapDioFailure(DioException error, {bool isRedeem = false}) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    final serverMessage = data is Map<String, dynamic>
        ? (data['error'] as String? ?? data['message'] as String?)
        : null;

    if (statusCode == 410) {
      return LicenseExpiredFailure(
        serverMessage ?? 'License key has expired',
      );
    }
    if (isRedeem &&
        (statusCode == 400 || statusCode == 404 || statusCode == 409)) {
      return InvalidLicenseKeyFailure(
        serverMessage ?? 'Invalid or already redeemed license key',
      );
    }
    return UnknownFailure(
      serverMessage ?? error.message ?? 'Activation request failed',
    );
  }
}
