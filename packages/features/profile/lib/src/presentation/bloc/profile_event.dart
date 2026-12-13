part of 'profile_bloc.dart';

sealed class ProfileEvent {
  const ProfileEvent();
}

final class ProfileLoaded extends ProfileEvent {
  const ProfileLoaded({this.force = false});

  final bool force;
}

final class ProfileUserIdCopied extends ProfileEvent {
  const ProfileUserIdCopied();
}
