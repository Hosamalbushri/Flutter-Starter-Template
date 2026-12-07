import 'package:architecture/architecture.dart';

import '../entities/push_installation_status.dart';

/// Backend API contract for Active-Account-Only push installation management.
///
/// User and session identities are derived server-side from the authenticated
/// JWT context attached by `AuthInterceptor`, never passed in request bodies.
abstract interface class PushRepository {
  /// Registers or updates the installation and creates/refreshes the
  /// authenticated account's subscription (`PUT /api/push/installation`).
  ///
  /// Passing `fcmToken: null` explicitly sends `"fcm_token": null`.
  Future<Result<PushInstallationStatus>> registerInstallation({
    required String installationId,
    required PushPlatform platform,
    String? fcmToken,
  });

  /// Activates the authenticated account on [installationId]
  /// (`PUT /api/push/installation/active-account`).
  Future<Result<PushInstallationStatus>> activateAccount({
    required String installationId,
  });

  /// Removes only the authenticated account's subscription on [installationId]
  /// (`DELETE /api/push/installation/subscription`).
  Future<Result<void>> removeSubscription({required String installationId});

  /// Removes [installationId] if no other accounts remain subscribed
  /// (`DELETE /api/push/installation`).
  Future<Result<void>> removeInstallation({required String installationId});
}
