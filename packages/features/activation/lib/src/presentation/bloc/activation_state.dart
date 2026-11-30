import 'package:architecture/architecture.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/activation.dart';

/// Immutable UI state for the activation screen.
@immutable
class ActivationState {
  ActivationState({
    EntitlementsSnapshot? snapshot,
    this.isLoading = false,
    this.isRedeeming = false,
    this.redeemSucceeded = false,
    this.failure,
  }) : snapshot = snapshot ?? EntitlementsSnapshot.freeDefaults();

  final EntitlementsSnapshot snapshot;
  final bool isLoading;
  final bool isRedeeming;
  final bool redeemSucceeded;
  final Failure? failure;

  ActivationState copyWith({
    EntitlementsSnapshot? snapshot,
    bool? isLoading,
    bool? isRedeeming,
    bool? redeemSucceeded,
    Failure? failure,
    bool clearFailure = false,
  }) => ActivationState(
    snapshot: snapshot ?? this.snapshot,
    isLoading: isLoading ?? this.isLoading,
    isRedeeming: isRedeeming ?? this.isRedeeming,
    redeemSucceeded: redeemSucceeded ?? false,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivationState &&
          other.snapshot == snapshot &&
          other.isLoading == isLoading &&
          other.isRedeeming == isRedeeming &&
          other.redeemSucceeded == redeemSucceeded &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(
    snapshot,
    isLoading,
    isRedeeming,
    redeemSucceeded,
    failure,
  );
}
