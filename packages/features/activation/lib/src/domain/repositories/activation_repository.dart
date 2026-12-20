import 'package:architecture/architecture.dart';

import '../entities/activation.dart';

/// Contract for fetching entitlements, redeeming license keys, and verifying
/// store receipts.
abstract interface class ActivationRepository {
  Future<Result<EntitlementsSnapshot>> getEntitlements({
    required String userId,
  });

  Future<Result<EntitlementsSnapshot>> redeemLicenseKey({
    required String userId,
    required String licenseKey,
  });

  Future<Result<EntitlementsSnapshot>> verifyReceipt({
    required String userId,
    required String provider,
    required String receiptToken,
  });

  Future<void> clearCachedEntitlements(String userId);
}
