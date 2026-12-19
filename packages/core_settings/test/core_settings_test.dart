import 'package:config/config.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CoreSettingsService', () {
    test('initializes defaults from EnvConfig', () {
      final service = CoreSettingsService(const EnvConfig());

      expect(service.config.environment, 'dev');
      expect(service.config.apiBaseUrl, 'http://localhost:8080');
      expect(service.config.defaultPageSize, 20);
      expect(service.isProduction, isFalse);
    });

    test('builds shared data with merged metadata and overrides', () {
      final service = CoreSettingsService(const EnvConfig())
        ..config = const CoreSettingsConfig(
          environment: 'staging',
          apiBaseUrl: 'https://staging.example.com',
          defaultPageSize: 50,
          metadata: <String, Object?>{
            'currency': 'SAR',
            'region': 'me-central',
          },
        );

      final shared = service.buildSharedData(
        overrides: <String, Object?>{'region': 'eu-west', 'locale': 'ar'},
      );

      expect(shared.environment, 'staging');
      expect(shared.pageSize, 50);
      expect(shared.attributes['currency'], 'SAR');
      expect(shared.attributes['region'], 'eu-west');
      expect(shared.attributes['locale'], 'ar');
      expect(service.readSetting<String>('currency'), 'SAR');
      expect(service.readSetting<int>('currency'), isNull);
    });
  });
}
