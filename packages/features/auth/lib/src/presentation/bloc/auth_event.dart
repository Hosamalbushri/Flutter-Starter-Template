part of 'auth_bloc.dart';

sealed class AuthEvent {
  const AuthEvent();
}

final class AuthSessionRestoreRequested extends AuthEvent {
  const AuthSessionRestoreRequested();
}

@immutable
final class AuthSessionCleared extends AuthEvent {
  const AuthSessionCleared({this.accountId});

  final String? accountId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSessionCleared && other.accountId == accountId;

  @override
  int get hashCode => accountId.hashCode;
}

@immutable
final class AuthErrorCleared extends AuthEvent {
  const AuthErrorCleared();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AuthErrorCleared;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class AuthSignInRequested extends AuthEvent {
  const AuthSignInRequested({
    required this.username,
    required this.password,
  });

  final String username;
  final String password;
}

final class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.username,
    required this.password,
  });

  final String username;
  final String password;
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

final class AuthSwitchAccountRequested extends AuthEvent {
  const AuthSwitchAccountRequested(this.userId);

  final String userId;
}

final class AuthSignOutAccountRequested extends AuthEvent {
  const AuthSignOutAccountRequested(this.userId);

  final String userId;
}
