import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/activation.dart';
import '../repositories/activation_repository.dart';

class RedeemLicenseParams {
  const RedeemLicenseParams({
    required this.userId,
    required this.licenseKey,
  });

  final String userId;
  final String licenseKey;
}

@injectable
class RedeemLicenseKeyUseCase
    extends UseCase<RedeemLicenseParams, EntitlementsSnapshot> {
  const RedeemLicenseKeyUseCase(this._repository);

  final ActivationRepository _repository;

  @override
  Future<Result<EntitlementsSnapshot>> call(RedeemLicenseParams param) {
    final normalized = param.licenseKey.trim().toUpperCase();
    if (normalized.isEmpty || normalized.length < 4) {
      return Future.value(const Err(InvalidLicenseKeyFailure()));
    }
    return runResultGuarded(
      () => _repository.redeemLicenseKey(
        userId: param.userId,
        licenseKey: normalized,
      ),
    );
  }
}
