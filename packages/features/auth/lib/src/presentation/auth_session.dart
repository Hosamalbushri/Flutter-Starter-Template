import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:network/network.dart';

import 'package:shared_contracts/shared_contracts.dart';
import 'bloc/auth_bloc.dart';
import 'bloc/auth_state.dart';

/// Maps an [AuthState] to the coarse [SessionStatus] the router reads.
///
/// A user is present (so [SessionStatus.authenticated]) while authenticated or
/// signing out; the session is settled with no user (so
/// [SessionStatus.unauthenticated]) on the initial/failed states; otherwise it
/// is still settling ([SessionStatus.unknown]).
SessionStatus sessionStatusFor(AuthState state) => switch (state) {
  AuthAuthenticated() || AuthSigningOut() => SessionStatus.authenticated,
  AuthSubmitting(:final activeUser) =>
    activeUser != null ? SessionStatus.authenticated : SessionStatus.unknown,
  AuthFailure(:final activeUser) =>
    activeUser != null
        ? SessionStatus.authenticated
        : SessionStatus.unauthenticated,
  AuthInitial() => SessionStatus.unauthenticated,
  AuthRestoring() => SessionStatus.unknown,
};

/// Adapts [AuthBloc] to the app-wide [Session] contract.
///
/// Keeps [AuthBloc] as the single source of truth while exposing only the
/// session surface other features need, so they don't depend on auth's
/// presentation layer.
class AuthSession extends ChangeNotifier implements Session {
  AuthSession(this._bloc, this._sessionTermination) {
    _subscription = _bloc.stream.listen((_) => notifyListeners());
    _terminationSubscription = _sessionTermination.accountTerminations.listen((
      accountId,
    ) {
      _bloc.add(AuthSessionCleared(accountId: accountId));
    });
  }

  final AuthBloc _bloc;
  final SessionTerminationNotifier _sessionTermination;
  late final StreamSubscription<AuthState> _subscription;
  late final StreamSubscription<String?> _terminationSubscription;

  @override
  AuthUser? get currentUser => switch (_bloc.state) {
    AuthAuthenticated(:final user) || AuthSigningOut(:final user) => user,
    AuthSubmitting(:final activeUser) ||
    AuthFailure(:final activeUser) => activeUser,
    _ => null,
  };

  @override
  List<AuthUser> get accounts => _bloc.accounts;

  @override
  bool get isSigningOut => _bloc.state is AuthSigningOut;

  @override
  SessionStatus get status => sessionStatusFor(_bloc.state);

  @override
  Future<void> restore() async {
    final settled = _bloc.stream.firstWhere(
      (state) =>
          state is AuthAuthenticated ||
          state is AuthInitial ||
          state is AuthFailure,
      orElse: () => _bloc.state,
    );
    _bloc.add(const AuthSessionRestoreRequested());
    await settled;
  }

  @override
  Future<void> switchAccount(String userId) async {
    if (currentUser?.id == userId) return;
    final settled = _bloc.stream.firstWhere(
      (state) => state is AuthAuthenticated || state is AuthFailure,
      orElse: () => _bloc.state,
    );
    _bloc.add(AuthSwitchAccountRequested(userId));
    await settled;
  }

  @override
  void signOutAccount(String userId) =>
      _bloc.add(AuthSignOutAccountRequested(userId));

  @override
  void signOut() => _bloc.add(const AuthSignOutRequested());

  @override
  void clearSession() => _bloc.add(const AuthSessionCleared());

  @override
  void dispose() {
    _subscription.cancel();
    _terminationSubscription.cancel();
    super.dispose();
  }
}
