import 'package:architecture/architecture.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../data/datasources/device_fingerprint_service.dart';
import '../../domain/entities/activation.dart';
import '../../domain/usecases/get_entitlements.dart';
import '../../domain/usecases/redeem_license_key.dart';
import '../live_entitlements_reader.dart';
import 'activation_state.dart';

@injectable
class ActivationCubit extends Cubit<ActivationState> {
  ActivationCubit(
    this._getEntitlements,
    this._redeemLicenseKey,
    this._entitlementsReader, [
    this._deviceFingerprint,
  ]) : super(ActivationState());

  final GetEntitlementsUseCase _getEntitlements;
  final RedeemLicenseKeyUseCase _redeemLicenseKey;
  final EntitlementsReader _entitlementsReader;
  final DeviceFingerprintService? _deviceFingerprint;

  Future<void> load(String userId) async {
    emit(state.copyWith(isLoading: true, clearFailure: true));
    final deviceCode = await _deviceFingerprint?.getFormattedDeviceCode();
    final result = await _getEntitlements(userId);
    switch (result) {
      case Ok<EntitlementsSnapshot>(:final value):
        _syncReader(value, userId: userId);
        emit(
          state.copyWith(
            snapshot: value,
            deviceCode: deviceCode,
            isLoading: false,
          ),
        );
      case Err<EntitlementsSnapshot>(:final failure):
        emit(
          state.copyWith(
            deviceCode: deviceCode,
            isLoading: false,
            failure: failure,
          ),
        );
    }
  }

  Future<void> redeemKey({
    required String userId,
    required String licenseKey,
  }) async {
    emit(state.copyWith(isRedeeming: true, clearFailure: true));
    final result = await _redeemLicenseKey(
      RedeemLicenseParams(userId: userId, licenseKey: licenseKey),
    );
    switch (result) {
      case Ok<EntitlementsSnapshot>(:final value):
        _syncReader(value, userId: userId);
        emit(
          state.copyWith(
            snapshot: value,
            isRedeeming: false,
            redeemSucceeded: true,
          ),
        );
      case Err<EntitlementsSnapshot>(:final failure):
        emit(state.copyWith(isRedeeming: false, failure: failure));
    }
  }

  void _syncReader(EntitlementsSnapshot snapshot, {String? userId}) {
    final reader = _entitlementsReader;
    if (reader is LiveEntitlementsReader) {
      reader.updateSnapshot(snapshot, userId: userId);
    }
  }
}
