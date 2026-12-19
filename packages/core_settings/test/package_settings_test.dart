import 'package:architecture/architecture.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';

class _SamplePackageSettings {
  const _SamplePackageSettings({
    required this.headerRight,
    required this.fontFamily,
  });

  factory _SamplePackageSettings.fromJson(Map<String, Object?> json) {
    return _SamplePackageSettings(
      headerRight: json['headerRight'] as String? ?? '',
      fontFamily: json['fontFamily'] as String? ?? 'dejavu_sans',
    );
  }

  final String headerRight;
  final String fontFamily;

  Map<String, Object?> toJson() => <String, Object?>{
    'headerRight': headerRight,
    'fontFamily': fontFamily,
  };
}

void main() {
  group('PrefsPackageSettingsRepository', () {
    late SharedPreferences prefs;
    late PrefsPackageSettingsRepository repository;

    const descriptor = PackageSettingsDescriptor<_SamplePackageSettings>(
      packageId: 'document_engine',
      defaultValue: _SamplePackageSettings(
        headerRight: '',
        fontFamily: 'dejavu_sans',
      ),
      fromJson: _SamplePackageSettings.fromJson,
      toJson: _toJson,
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      repository = PrefsPackageSettingsRepository(prefs);
    });

    test('registers descriptor and returns default when unset', () {
      repository.register(descriptor);

      expect(repository.listRegisteredPackageIds(), ['document_engine']);

      final result = repository.getSettings(descriptor);
      expect(result, isA<Ok<_SamplePackageSettings>>());
      final settings = (result as Ok<_SamplePackageSettings>).value;
      expect(settings.fontFamily, 'dejavu_sans');
      expect(settings.headerRight, isEmpty);
    });

    test('saves, reads, and resets typed package settings', () async {
      await repository.saveSettings(
        descriptor,
        const _SamplePackageSettings(
          headerRight: 'NexaBiz Co.',
          fontFamily: 'cairo',
        ),
      );

      final loaded =
          (repository.getSettings(descriptor) as Ok<_SamplePackageSettings>)
              .value;
      expect(loaded.headerRight, 'NexaBiz Co.');
      expect(loaded.fontFamily, 'cairo');

      final raw =
          (repository.getRawSettings('document_engine')
                  as Ok<Map<String, Object?>>)
              .value;
      expect(raw['fontFamily'], 'cairo');

      final reset =
          (await repository.resetSettings(descriptor)
                  as Ok<_SamplePackageSettings>)
              .value;
      expect(reset.fontFamily, 'dejavu_sans');
      expect(
        (repository.getSettings(descriptor) as Ok<_SamplePackageSettings>)
            .value
            .headerRight,
        isEmpty,
      );
    });

    test('registers dynamic sections and resets raw settings', () async {
      const section = PackageSettingsSection(
        packageId: 'sample_pkg',
        title: 'Sample Package',
        fields: <SettingsFieldDefinition>[
          SettingsFieldDefinition(
            key: 'font',
            label: 'Font',
            type: SettingsFieldType.select,
            defaultValue: 'dejavu_sans',
            options: <String>['dejavu_sans', 'cairo'],
          ),
        ],
      );
      repository.registerSection(section);

      expect(repository.listSections(), hasLength(1));
      final initial =
          (repository.getRawSettings('sample_pkg') as Ok<Map<String, Object?>>)
              .value;
      expect(initial['font'], 'dejavu_sans');

      await repository.saveRawSettings('sample_pkg', <String, Object?>{
        'font': 'cairo',
      });
      final updated =
          (repository.getRawSettings('sample_pkg') as Ok<Map<String, Object?>>)
              .value;
      expect(updated['font'], 'cairo');

      final reset =
          (await repository.resetRawSettings('sample_pkg')
                  as Ok<Map<String, Object?>>)
              .value;
      expect(reset['font'], 'dejavu_sans');
    });

    test('delegates reads and writes to attached sync bridge', () async {
      final bridge = _FakeSyncBridge();
      repository.setSyncBridge(bridge);

      await repository.saveRawSettings('sample_pkg', <String, Object?>{
        'font': 'courier',
      });
      expect(bridge.stored['sample_pkg'], isNotNull);

      bridge.stored['sample_pkg'] = '{"font":"times"}';
      final loaded =
          (repository.getRawSettings('sample_pkg') as Ok<Map<String, Object?>>)
              .value;
      expect(loaded['font'], 'times');

      await repository.resetRawSettings('sample_pkg');
      expect(bridge.stored.containsKey('sample_pkg'), isFalse);
    });

    test(
      'isolates package settings and detaches sync bridge on account switch',
      () async {
        final bridgeA = _FakeSyncBridge();
        repository.setAccountScope('user_a');
        repository.setSyncBridge(bridgeA);
        await repository.saveRawSettings('sample_pkg', <String, Object?>{
          'font': 'cairo',
        });

        repository.setAccountScope('user_b');
        final userBInitial =
            (repository.getRawSettings('sample_pkg')
                    as Ok<Map<String, Object?>>)
                .value;
        expect(userBInitial, isEmpty);

        await repository.saveRawSettings('sample_pkg', <String, Object?>{
          'font': 'tradi',
        });

        repository.setAccountScope('user_a');
        final userALoaded =
            (repository.getRawSettings('sample_pkg')
                    as Ok<Map<String, Object?>>)
                .value;
        expect(userALoaded['font'], 'cairo');
      },
    );
  });
}

class _FakeSyncBridge implements PackageSettingsLocalSyncBridge {
  final Map<String, String> stored = <String, String>{};

  @override
  String? readPayloadJson(String packageId) => stored[packageId];

  @override
  Future<void> writePayloadJson(String packageId, String payloadJson) async {
    stored[packageId] = payloadJson;
  }

  @override
  Future<void> deletePayload(String packageId) async {
    stored.remove(packageId);
  }
}

Map<String, Object?> _toJson(_SamplePackageSettings value) => value.toJson();
