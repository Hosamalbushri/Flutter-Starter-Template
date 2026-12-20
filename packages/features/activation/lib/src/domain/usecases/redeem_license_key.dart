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
    final trimmed = param.licenseKey.trim();
    if (trimmed.isEmpty || trimmed.length < 4) {
      return Future.value(const Err(InvalidLicenseKeyFailure()));
    }
    final upper = trimmed.toUpperCase();
    final normalized = upper.startsWith('FST1.')
        ? 'FST1.${trimmed.substring(5)}'
        : upper.startsWith('FST2.')
        ? 'FST2.${trimmed.substring(5)}'
        : upper;
    return runResultGuarded(
      () => _repository.redeemLicenseKey(
        userId: param.userId,
        licenseKey: normalized,
      ),
    );
  }
}
