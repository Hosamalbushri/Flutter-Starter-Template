import 'package:flutter/foundation.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_contracts/shared_contracts.dart';

/// Mocks and fakes for the cross-feature `shared_contracts` types.
///
/// These doubles reference only `shared_contracts`/`architecture`, so they live
/// in `test_utils` and are reused by feature tests and the app-level widget
/// tests alike.

class MockActivityNotifier extends Mock implements ActivityNotifier {}

class MockDashboardDataReader extends Mock implements DashboardDataReader {}

class MockBookmarkStatsReader extends Mock implements BookmarkStatsReader {}

class MockCollectionsReader extends Mock implements CollectionsReader {}

class MockBookmarkSummariesReader extends Mock
    implements BookmarkSummariesReader {}

/// In-memory [Session] double for widget tests.
class FakeSession extends ChangeNotifier implements Session {
  FakeSession({
    this.currentUser,
    List<AuthUser>? accounts,
    this.isSigningOut = false,
    SessionStatus? status,
  }) : accounts =
           accounts ??
           (currentUser != null ? [currentUser] : const <AuthUser>[]),
       status =
           status ??
           (currentUser != null
               ? SessionStatus.authenticated
               : SessionStatus.unauthenticated);

  @override
  AuthUser? currentUser;

  @override
  List<AuthUser> accounts;

  @override
  bool isSigningOut;

  @override
  SessionStatus status;

  @override
  Future<void> restore() async {}

  @override
  Future<void> switchAccount(String userId) async {
    final target = accounts.where((a) => a.id == userId).firstOrNull;
    if (target == null) return;
    currentUser = target;
    status = SessionStatus.authenticated;
    notifyListeners();
  }

  @override
  void signOutAccount(String userId) {
    accounts = accounts.where((a) => a.id != userId).toList();
    if (currentUser?.id == userId) {
      currentUser = accounts.firstOrNull;
      status = currentUser != null
          ? SessionStatus.authenticated
          : SessionStatus.unauthenticated;
    }
    notifyListeners();
  }

  @override
  void signOut() {
    currentUser = null;
    accounts = const <AuthUser>[];
    isSigningOut = false;
    status = SessionStatus.unauthenticated;
    notifyListeners();
  }

  @override
  void clearSession() {
    currentUser = null;
    accounts = const <AuthUser>[];
    isSigningOut = false;
    status = SessionStatus.unauthenticated;
    notifyListeners();
  }
}
