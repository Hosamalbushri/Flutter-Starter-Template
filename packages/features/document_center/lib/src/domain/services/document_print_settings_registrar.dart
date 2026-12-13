import 'package:core_settings/core_settings.dart';

/// Declarative settings section owned by `document_center` / `document_engine`
/// and displayed dynamically by `feature_core_settings`.
const PackageSettingsSection documentPrintSettingsSection =
    PackageSettingsSection(
      packageId: 'document_engine',
      title: 'PDF Print Settings',
      subtitle: 'Header columns, footer text, and print font family',
      fields: <SettingsFieldDefinition>[
        SettingsFieldDefinition(
          key: 'headerRightText',
          label: 'Right Header Column',
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'headerCenterText',
          label: 'Center Header Column',
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'headerLeftText',
          label: 'Left Header Column',
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'footerText',
          label: 'Footer Text',
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'fontFamily',
          label: 'Print Font Family',
          type: SettingsFieldType.select,
          defaultValue: 'dejavu_sans',
          options: <String>['dejavu_sans', 'cairo', 'amiri', 'roboto'],
        ),
      ],
    );

/// Registers [documentPrintSettingsSection] into [repository].
void registerDocumentPrintSettings(PackageSettingsRepository repository) {
  repository.registerSection(documentPrintSettingsSection);
}
