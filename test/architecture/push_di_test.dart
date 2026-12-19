import 'package:analytics/analytics.dart';
import 'package:app_platform/app_platform.dart';
import 'package:config/config.dart';
import 'package:database/database.dart';
import 'package:feature_notifications/feature_notifications.dart';
import 'package:flutter_starter_template/app/di/injection.dart'
    show configureFirebaseRuntimeBindings;
import 'package:flutter_starter_template/app/firebase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart' show GetItHelper;
import 'package:network/network.dart';
import 'package:rev_sync/rev_sync.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:storage/storage.dart';
import 'package:test_utils/test_utils.dart';

class _MockStore extends Mock implements Store {}

class _MockConnectivitySource extends Mock implements ConnectivitySource {}

void main() {
  test(
    'InstallationIdStore and PushRepository resolve without Firebase and '
    'InstallationIdStore is application-wide across account scopes',
    () async {
      SharedPreferences.setMockInitialValues({});
      final locator = GetIt.asNewInstance()
        ..allowReassignment = kFirebaseEnabled;
      final helper = GetItHelper(locator);
      addTearDown(locator.reset);

      await AnalyticsPackageModule().init(helper);
      await ConfigPackageModule().init(helper);
      await StoragePackageModule().init(helper);
      await NetworkPackageModule().init(helper);
      await SharedContractsPackageModule().init(helper);

      locator
        ..registerSingleton<Store>(_MockStore())
        ..registerSingleton<ConnectivitySource>(_MockConnectivitySource());

      await FeatureNotificationsPackageModule().init(helper);
      configureFirebaseRuntimeBindings(locator);

      if (kFirebaseEnabled) {
        locator
          ..registerLazySingleton<AnalyticsService>(NoOpAnalyticsService.new)
          ..registerLazySingleton<CrashReporter>(NoOpCrashReporter.new)
          ..registerLazySingleton<PerformanceTracker>(
            NoOpPerformanceTracker.new,
          );
      }

      final idStoreBefore = locator<InstallationIdStore>();

      expect(idStoreBefore, isA<SecureInstallationIdStore>());
      expect(locator.isRegistered<NotificationsBloc>(), isTrue);

      // Simulate an account scope push/pop: InstallationIdStore remains the same
      // application-wide singleton instance.
      locator.pushNewScope(scopeName: 'account');
      await FeatureNotificationsPackageModule().init(helper);
      expect(identical(locator<InstallationIdStore>(), idStoreBefore), isTrue);
      await locator.popScope();

      expect(identical(locator<InstallationIdStore>(), idStoreBefore), isTrue);
    },
  );
}
