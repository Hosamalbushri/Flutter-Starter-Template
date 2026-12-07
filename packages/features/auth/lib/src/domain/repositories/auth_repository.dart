import 'package:architecture/architecture.dart';
import 'package:shared_contracts/shared_contracts.dart';

abstract interface class AuthRepository {
  Future<Result<AuthUser>> signIn({
    required String username,
    required String password,
  });

  Future<Result<AuthUser>> register({
    required String username,
    required String password,
  });

  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<Result<void>> signOut();

  /// Clears sensitive local session state after refresh-token rejection.
  /// Unlike [signOut], this never calls the backend logout endpoint.
  Future<Result<void>> expireSession();

  /// Removes only [userId]'s expired local session, preserving other saved
  /// accounts and returning the next active fallback account (if any).
  Future<Result<AuthUser?>> expireAccountSession(String userId);

  /// Permanently deletes the current account on the server and clears the
  /// local session. Unlike [signOut], the local session is only cleared when
  /// the server confirms the deletion, so a failure leaves the user signed in.
  Future<Result<void>> deleteAccount();

  /// Loads any persisted session and attempts to refresh its access token.
  /// Returns `Ok(user)` if a valid session can be restored, otherwise `Err`.
  Future<Result<AuthUser>> restoreSession();

  /// Switches the active account to [userId] and validates/refreshes its token.
  Future<Result<AuthUser>> switchAccount(String userId);

  /// Signs out of [userId] only, preserving other saved accounts. Returns the
  /// next active account (if any).
  Future<Result<AuthUser?>> signOutAccount(String userId);

  AuthUser? get currentUser;
  List<AuthUser> get accounts;
}
