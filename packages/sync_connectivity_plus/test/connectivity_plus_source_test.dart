import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_connectivity_plus/sync_connectivity_plus.dart';

class _FakeConnectivity implements Connectivity {
  _FakeConnectivity(this.initial, this._stream);

  final List<ConnectivityResult> initial;
  final Stream<List<ConnectivityResult>> _stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => initial;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _stream;
}

void main() {
  group('ConnectivityPlusSource', () {
    test('isOnline returns true when any non-none result is present', () async {
      final source = ConnectivityPlusSource(
        _FakeConnectivity(const [
          ConnectivityResult.wifi,
        ], const Stream.empty()),
      );

      expect(await source.isOnline(), isTrue);
    });

    test('isOnline returns false when only ConnectivityResult.none', () async {
      final source = ConnectivityPlusSource(
        _FakeConnectivity(const [
          ConnectivityResult.none,
        ], const Stream.empty()),
      );

      expect(await source.isOnline(), isFalse);
    });

    test('onOnlineChanged maps connectivity lists to booleans', () async {
      final controller = StreamController<List<ConnectivityResult>>();
      final source = ConnectivityPlusSource(
        _FakeConnectivity(const [ConnectivityResult.none], controller.stream),
      );

      final emissions = <bool>[];
      final sub = source.onOnlineChanged.listen(emissions.add);

      controller.add(const [ConnectivityResult.mobile]);
      controller.add(const [ConnectivityResult.none]);
      await pumpEventQueue();
      await sub.cancel();
      await controller.close();

      expect(emissions, [true, false]);
    });
  });
}
