import 'dart:async';

import 'package:injectable/injectable.dart';

/// Broadcasts a genuine server-side session rejection to the application.
///
/// The notifier deliberately lives in the network package: token refresh can
/// report expiration without depending on the authentication feature. A
/// termination generation is emitted at most once per account until [reset] is
/// called by a successful refresh or sign-in.
@lazySingleton
class SessionTerminationNotifier {
  final StreamController<void> _controller = StreamController<void>.broadcast(
    sync: true,
  );
  final StreamController<String?> _accountController =
      StreamController<String?>.broadcast(sync: true);
  final Set<String?> _terminatedAccounts = <String?>{};

  Stream<void> get terminations => _controller.stream;

  /// Emits the `accountId` (or `null` for legacy un-scoped sessions) whose
  /// session was rejected by the server.
  Stream<String?> get accountTerminations => _accountController.stream;

  bool get isTerminated => _terminatedAccounts.isNotEmpty;

  bool isAccountTerminated(String? accountId) =>
      _terminatedAccounts.contains(accountId);

  void notifyTerminated({String? accountId}) {
    if (_terminatedAccounts.contains(accountId)) return;
    _terminatedAccounts.add(accountId);
    _accountController.add(accountId);
    _controller.add(null);
  }

  void reset({String? accountId}) {
    if (accountId == null) {
      _terminatedAccounts.clear();
    } else {
      _terminatedAccounts.remove(accountId);
    }
  }
}
