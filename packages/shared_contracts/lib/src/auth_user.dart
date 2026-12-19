import 'package:flutter/foundation.dart' show immutable;

/// Authenticated user identity exposed to the presentation layer.
@immutable
class AuthUser {
  const AuthUser({required this.id, required this.username});

  final String id;
  final String username;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthUser && id == other.id && username == other.username;

  @override
  int get hashCode => Object.hash(id, username);
}
