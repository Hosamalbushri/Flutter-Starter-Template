import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:network/network.dart';

import '../../domain/entities/push_installation_status.dart';
import '../../domain/repositories/push_repository.dart';
import '../datasources/push_remote_data_source.dart';
import '../models/push_installation_id_request.dart';
import '../models/push_installation_request.dart';
import '../models/push_installation_response_dto.dart';

@LazySingleton(as: PushRepository)
class PushRepositoryImpl implements PushRepository {
  PushRepositoryImpl(this._remote);

  final PushRemoteDataSource _remote;

  @override
  Future<Result<PushInstallationStatus>> registerInstallation({
    required String installationId,
    required PushPlatform platform,
    String? fcmToken,
  }) async {
    final trimmedId = installationId.trim();
    if (trimmedId.isEmpty) {
      return const Err(ValidationFailure('installation_id is required'));
    }
    if (fcmToken != null && fcmToken.trim().isEmpty) {
      return const Err(ValidationFailure('fcm_token must not be empty'));
    }

    try {
      final dto = await _remote.registerInstallation(
        PushInstallationRequest(
          installationId: trimmedId,
          fcmToken: fcmToken,
          platform: platform.wireValue,
        ),
      );
      return Ok(_toEntity(dto));
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object {
      return const Err(UnknownFailure('Unexpected server response'));
    }
  }

  @override
  Future<Result<PushInstallationStatus>> activateAccount({
    required String installationId,
  }) async {
    final trimmedId = installationId.trim();
    if (trimmedId.isEmpty) {
      return const Err(ValidationFailure('installation_id is required'));
    }

    try {
      final dto = await _remote.activateAccount(
        PushInstallationIdRequest(installationId: trimmedId),
      );
      return Ok(_toEntity(dto));
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object {
      return const Err(UnknownFailure('Unexpected server response'));
    }
  }

  @override
  Future<Result<void>> removeSubscription({
    required String installationId,
  }) async {
    final trimmedId = installationId.trim();
    if (trimmedId.isEmpty) {
      return const Err(ValidationFailure('installation_id is required'));
    }

    try {
      await _remote.removeSubscription(
        PushInstallationIdRequest(installationId: trimmedId),
      );
      return const Ok(null);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object {
      return const Err(UnknownFailure('Unexpected server response'));
    }
  }

  @override
  Future<Result<void>> removeInstallation({
    required String installationId,
  }) async {
    final trimmedId = installationId.trim();
    if (trimmedId.isEmpty) {
      return const Err(ValidationFailure('installation_id is required'));
    }

    try {
      await _remote.removeInstallation(
        PushInstallationIdRequest(installationId: trimmedId),
      );
      return const Ok(null);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object {
      return const Err(UnknownFailure('Unexpected server response'));
    }
  }

  PushInstallationStatus _toEntity(PushInstallationResponseDto dto) =>
      PushInstallationStatus(
        installationId: dto.installationId,
        platform: PushPlatform.fromWire(dto.platform),
        isActive: dto.isActive,
      );

  Failure _mapDioError(DioException e) {
    final status = e.response?.statusCode;
    final message = _extractMessage(e.response?.data);
    return switch (status) {
      400 => ValidationFailure(message ?? 'Invalid push request'),
      401 => NoSessionFailure(message ?? 'Authentication required'),
      404 => NotFoundFailure(
        message ?? 'Push installation or subscription not found',
      ),
      409 => UnknownFailure(message ?? 'Push installation conflict'),
      _ => UnknownFailure(message ?? e.message ?? 'Network error'),
    };
  }

  String? _extractMessage(Object? body) {
    if (body is Map<String, dynamic>) {
      final message = body['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    return null;
  }
}
