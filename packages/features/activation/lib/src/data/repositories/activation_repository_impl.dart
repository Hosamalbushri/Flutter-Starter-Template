import 'package:architecture/architecture.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/activation.dart';
import '../../domain/repositories/activation_repository.dart';
import '../../locator.dart';
import '../datasources/activation_local_data_source.dart';
import '../datasources/activation_remote_data_source.dart';
import '../datasources/device_fingerprint_service.dart';
import '../datasources/offline_license_verifier.dart';
import '../models/activation_dto.dart';

@LazySingleton(as: ActivationRepository)
class ActivationRepositoryImpl implements ActivationRepository {
  ActivationRepositoryImpl(
    this._local,
    this._offlineVerifier,
    this._deviceFingerprint, [
    Dio? dio,
  ]) : _remote = dio == null ? null : ActivationRemoteDataSource(dio);

  @factoryMethod
  factory ActivationRepositoryImpl.fromDi(
    ActivationLocalDataSource local,
    OfflineLicenseVerifier offlineVerifier,
    DeviceFingerprintService deviceFingerprint,
  ) => ActivationRepositoryImpl(
    local,
    offlineVerifier,
    deviceFingerprint,
    getIt.isRegistered<Dio>() ? getIt<Dio>() : null,
  );

  final ActivationLocalDataSource _local;
  final OfflineLicenseVerifier _offlineVerifier;
  final DeviceFingerprintService _deviceFingerprint;
  final ActivationRemoteDataSource? _remote;

  @override
  Future<Result<EntitlementsSnapshot>> getEntitlements({
    required String userId,
  }) async {
    final deviceId = await _deviceFingerprint.getRawDeviceId();
    final remote = _remote;
    if (remote != null) {
      try {
        final dto = await remote.getEntitlements();
        if (dto.plan == 'free') {
          final offlineLicense = await _local.readValidOfflineLicense(
            userId: userId,
            deviceId: deviceId,
          );
          if (offlineLicense != null) return Ok(offlineLicense);
        }
        await _local.save(userId: userId, dto: dto, deviceId: deviceId);
        return Ok(dto.toDomain());
      } on DioException catch (error) {
        final cached = await _local.readValidCache(
          userId: userId,
          deviceId: deviceId,
        );
        if (cached != null) return Ok(cached);
        return Err(_mapDioFailure(error));
      }
    }

    final localCached = await _local.readValidCache(
      userId: userId,
      deviceId: deviceId,
      ignoreGracePeriod: true,
    );
    return Ok(localCached ?? EntitlementsSnapshot.freeDefaults());
  }

  @override
  Future<Result<EntitlementsSnapshot>> redeemLicenseKey({
    required String userId,
    required String licenseKey,
  }) async {
    final deviceId = await _deviceFingerprint.getRawDeviceId();
    final offlineDto = await _offlineVerifier.verify(
      licenseKey,
      currentDeviceId: deviceId,
    );
    if (offlineDto != null) {
      final claimed = await _local.claimOfflineLicenseKey(
        userId: userId,
        licenseKey: licenseKey,
      );
      if (!claimed) {
        return const Err(
          InvalidLicenseKeyFailure(
            'This license key has already been redeemed by another account.',
          ),
        );
      }
      await _local.save(
        userId: userId,
        dto: offlineDto,
        deviceId: deviceId,
        isOfflineLicense: true,
      );
      return Ok(offlineDto.toDomain());
    }

    final remote = _remote;
    if (remote != null) {
      try {
        final dto = await remote.redeemLicenseKey(
          RedeemLicenseRequestDto(licenseKey: licenseKey),
        );
        await _local.save(userId: userId, dto: dto, deviceId: deviceId);
        return Ok(dto.toDomain());
      } on DioException catch (error) {
        return Err(_mapDioFailure(error, isRedeem: true));
      }
    }

    return const Err(InvalidLicenseKeyFailure());
  }

  @override
  Future<Result<EntitlementsSnapshot>> verifyReceipt({
    required String userId,
    required String provider,
    required String receiptToken,
  }) async {
    final remote = _remote;
    if (remote != null) {
      try {
        final dto = await remote.verifyReceipt(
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

    return const Err(
      UnknownFailure('Store receipt verification requires network access'),
    );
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
