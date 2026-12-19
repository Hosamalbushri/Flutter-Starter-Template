import 'package:analytics/analytics.dart';
import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/expire_session.dart';
import '../../domain/usecases/register.dart';
import '../../domain/usecases/restore_session.dart';
import '../../domain/usecases/sign_in.dart';
import '../../domain/usecases/sign_out.dart';
import 'auth_state.dart';

part 'auth_event.dart';

@lazySingleton
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required this._signIn,
    required this._register,
    required this._signOut,
    required this._restoreSession,
    required this._expireSession,
    required this._analytics,
    this._repository,
  }) : super(const AuthState.initial()) {
    on<AuthSessionRestoreRequested>(
      _onSessionRestoreRequested,
      transformer: droppable(),
    );
    on<AuthSessionCleared>(_onSessionCleared, transformer: droppable());
    on<AuthSignInRequested>(_onSignInRequested, transformer: droppable());
    on<AuthRegisterRequested>(_onRegisterRequested, transformer: droppable());
    on<AuthSignOutRequested>(_onSignOutRequested, transformer: droppable());
    on<AuthSwitchAccountRequested>(
      _onSwitchAccountRequested,
      transformer: droppable(),
    );
    on<AuthSignOutAccountRequested>(
      _onSignOutAccountRequested,
      transformer: droppable(),
    );
    on<AuthErrorCleared>(_onErrorCleared);
  }

  final SignInUseCase _signIn;
  final RegisterUseCase _register;
  final SignOutUseCase _signOut;
  final RestoreSessionUseCase _restoreSession;
  final ExpireSessionUseCase _expireSession;
  final AnalyticsService _analytics;
  final AuthRepository? _repository;

  /// All persisted accounts on this device.
  List<AuthUser> get accounts {
    final repoAccounts = _repository?.accounts;
    if (repoAccounts != null && repoAccounts.isNotEmpty) return repoAccounts;
    return switch (state) {
      AuthAuthenticated(:final user) || AuthSigningOut(:final user) => [user],
      _ => const [],
    };
  }

  Future<void> _onSessionRestoreRequested(
    AuthSessionRestoreRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.restoring());
    final result = await _restoreSession();
    switch (result) {
      case Ok(value: final user):
        _analytics.setCurrentUser(user.id).fire();
        emit(AuthState.authenticated(user));
      case Err(failure: NoSessionFailure()):
        // Expected on first launch / after sign-out — not an error.
        _analytics.setCurrentUser(null).fire();
        emit(const AuthState.initial());
      case Err(:final failure):
        _analytics.setCurrentUser(null).fire();
        emit(AuthState.failure(failure));
    }
  }

  Future<void> _onSessionCleared(
    AuthSessionCleared event,
    Emitter<AuthState> emit,
  ) async {
    final repo = _repository;
    final targetId = event.accountId;
    final activeUser = _activeUserFromState(state);

    // Late termination for an account that is no longer active: remove only
    // that account's local session and keep the currently active user intact.
    if (targetId != null &&
        activeUser != null &&
        targetId != activeUser.id &&
        repo != null) {
      await repo.expireAccountSession(targetId);
      if (state is AuthAuthenticated) {
        emit(AuthState.authenticated(activeUser));
      }
      return;
    }

    if (targetId != null && repo != null) {
      final result = await repo.expireAccountSession(targetId);
      final nextUser = switch (result) {
        Ok(value: final u) => u,
        Err() => null,
      };
      if (nextUser != null) {
        _analytics.setCurrentUser(nextUser.id).fire();
        emit(AuthState.authenticated(nextUser));
      } else {
        _analytics.setCurrentUser(null).fire();
        emit(const AuthState.initial());
      }
      return;
    }

    await _expireSession();
    final fallbackUser = repo?.currentUser;
    if (fallbackUser != null) {
      _analytics.setCurrentUser(fallbackUser.id).fire();
      emit(AuthState.authenticated(fallbackUser));
    } else {
      _analytics.setCurrentUser(null).fire();
      emit(const AuthState.initial());
    }
  }

  AuthUser? _activeUserFromState(AuthState s) => switch (s) {
    AuthAuthenticated(:final user) || AuthSigningOut(:final user) => user,
    AuthSubmitting(:final activeUser) ||
    AuthFailure(:final activeUser) => activeUser,
    _ => null,
  };

  Future<void> _onSignInRequested(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    final previousUser = _activeUserFromState(state);
    emit(AuthState.submitting(activeUser: previousUser));
    final result = await _signIn((
      username: event.username,
      password: event.password,
    ));
    switch (result) {
      case Ok(value: final user):
        _analytics.setCurrentUser(user.id).fire();
        _analytics.logLogin(method: 'password').fire();
        emit(AuthState.authenticated(user));
      case Err(:final failure):
        _analytics
            .trackLoginFailed(errorType: failure.runtimeType.toString())
            .fire();
        emit(AuthState.failure(failure, activeUser: previousUser));
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    final previousUser = _activeUserFromState(state);
    emit(AuthState.submitting(activeUser: previousUser));
    final result = await _register((
      username: event.username,
      password: event.password,
    ));
    switch (result) {
      case Ok(value: final user):
        _analytics.setCurrentUser(user.id).fire();
        _analytics.logSignUp(signUpMethod: 'password').fire();
        emit(AuthState.authenticated(user));
      case Err(:final failure):
        _analytics
            .trackLoginFailed(errorType: failure.runtimeType.toString())
            .fire();
        emit(AuthState.failure(failure, activeUser: previousUser));
    }
  }

  Future<void> _onSignOutRequested(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is AuthAuthenticated) {
      emit(AuthState.signingOut(current.user));
    }
    final result = await _signOut();
    _analytics.setCurrentUser(null).fire();
    if (result case Ok<void>()) {
      _analytics.trackSignOut().fire();
    }
    // Sign-out is best-effort: drop session locally regardless of result so the
    // user isn't stuck if the server call failed.
    emit(const AuthState.initial());
  }

  Future<void> _onSwitchAccountRequested(
    AuthSwitchAccountRequested event,
    Emitter<AuthState> emit,
  ) async {
    final repo = _repository;
    if (repo == null) return;
    final result = await repo.switchAccount(event.userId);
    switch (result) {
      case Ok(value: final user):
        _analytics.setCurrentUser(user.id).fire();
        emit(AuthState.authenticated(user));
      case Err(:final failure):
        emit(AuthState.failure(failure));
    }
  }

  Future<void> _onSignOutAccountRequested(
    AuthSignOutAccountRequested event,
    Emitter<AuthState> emit,
  ) async {
    final repo = _repository;
    if (repo == null) {
      add(const AuthSignOutRequested());
      return;
    }
    final result = await repo.signOutAccount(event.userId);
    switch (result) {
      case Ok(value: final nextUser):
        if (nextUser != null) {
          _analytics.setCurrentUser(nextUser.id).fire();
          emit(AuthState.authenticated(nextUser));
        } else {
          _analytics.setCurrentUser(null).fire();
          _analytics.trackSignOut().fire();
          emit(const AuthState.initial());
        }
      case Err():
        _analytics.setCurrentUser(null).fire();
        emit(const AuthState.initial());
    }
  }

  void _onErrorCleared(AuthErrorCleared event, Emitter<AuthState> emit) {
    final current = state;
    if (current is! AuthFailure) return;
    final activeUser = current.activeUser;
    if (activeUser != null) {
      emit(AuthState.authenticated(activeUser));
    } else {
      emit(const AuthState.initial());
    }
  }
}
