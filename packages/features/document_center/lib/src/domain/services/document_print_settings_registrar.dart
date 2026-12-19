import 'package:architecture/architecture.dart';
import 'package:core_settings/core_settings.dart';
import 'package:document_engine/document_engine.dart';

/// Typed descriptor for [DocumentEngineSettings] stored in `core_settings`.
const PackageSettingsDescriptor<DocumentEngineSettings>
documentEngineSettingsDescriptor =
    PackageSettingsDescriptor<DocumentEngineSettings>(
      packageId: 'document_engine',
      defaultValue: DocumentEngineSettings(),
      fromJson: DocumentEngineSettings.fromJson,
      toJson: _settingsToJson,
    );

Map<String, Object?> _settingsToJson(DocumentEngineSettings value) =>
    value.toJson();

/// Declarative settings section exposing all 23 configurable options of
/// `document_engine` with Arabic & English labels so `feature_core_settings`
/// renders them dynamically in the active app locale.
const PackageSettingsSection documentPrintSettingsSection =
    PackageSettingsSection(
      packageId: 'document_engine',
      title: 'Document & Print Settings',
      localizedTitles: <String, String>{
        'ar': 'إعدادات المستندات والطباعة',
      },
      subtitle:
          'PDF header/footer, fonts, layout, CSV/XLSX/JSON export, and thermal',
      localizedSubtitles: <String, String>{
        'ar':
            'ترويسة وتذييل PDF والخطوط والتخطيط وتصدير CSV/XLSX/JSON والحرارية',
      },
      fields: <SettingsFieldDefinition>[
        SettingsFieldDefinition(
          key: 'headerRightText',
          label: 'Right Header Column',
          localizedLabels: <String, String>{'ar': 'العمود الأيمن للترويسة'},
          type: SettingsFieldType.multiline,
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'headerCenterLogoBase64',
          label: 'Company Logo (Header Center)',
          localizedLabels: <String, String>{
            'ar': 'شعار الشركة (وسط الترويسة)',
          },
          type: SettingsFieldType.image,
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'headerLeftText',
          label: 'Left Header Column',
          localizedLabels: <String, String>{'ar': 'العمود الأيسر للترويسة'},
          type: SettingsFieldType.multiline,
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'footerText',
          label: 'Footer Text',
          localizedLabels: <String, String>{'ar': 'نص التذييل'},
          defaultValue: '',
        ),
        SettingsFieldDefinition(
          key: 'repeatHeaderOnAllPages',
          label: 'Repeat Header on All Pages',
          localizedLabels: <String, String>{
            'ar': 'تثبيت الرأس في جميع الصفحات',
          },
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'repeatTableHeaderOnAllPages',
          label: 'Repeat Table Header on All Pages',
          localizedLabels: <String, String>{
            'ar': 'تثبيت رأس الجدول في جميع الصفحات',
          },
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'fontFamily',
          label: 'Print Font Family',
          localizedLabels: <String, String>{'ar': 'نوع خط الطباعة'},
          type: SettingsFieldType.font,
          defaultValue: 'tradi',
          options: <String>[
            'tradi',
            'cairo',
            'dejavu_sans',
            'helvetica',
            'courier',
            'times',
          ],
        ),
        SettingsFieldDefinition(
          key: 'pageSize',
          label: 'PDF Paper Size',
          localizedLabels: <String, String>{'ar': 'حجم ورق PDF'},
          type: SettingsFieldType.select,
          defaultValue: 'a4',
          options: <String>['a4', 'a5', 'letter'],
        ),
        SettingsFieldDefinition(
          key: 'orientation',
          label: 'PDF Orientation',
          localizedLabels: <String, String>{'ar': 'اتجاه صفحة PDF'},
          type: SettingsFieldType.select,
          defaultValue: 'portrait',
          options: <String>['portrait', 'landscape'],
        ),
        SettingsFieldDefinition(
          key: 'layoutStyle',
          label: 'PDF Layout Style',
          localizedLabels: <String, String>{'ar': 'نمط تخطيط PDF'},
          type: SettingsFieldType.select,
          defaultValue: 'standardTable',
          options: <String>['standardTable', 'compactTable', 'detailedCards'],
        ),
        SettingsFieldDefinition(
          key: 'margin',
          label: 'Page Margin (pt)',
          localizedLabels: <String, String>{'ar': 'هامش الصفحة (نقطة)'},
          type: SettingsFieldType.number,
          defaultValue: 32.0,
        ),
        SettingsFieldDefinition(
          key: 'titleFontSize',
          label: 'Title Font Size',
          localizedLabels: <String, String>{'ar': 'حجم خط العنوان'},
          type: SettingsFieldType.number,
          defaultValue: 18.0,
        ),
        SettingsFieldDefinition(
          key: 'subtitleFontSize',
          label: 'Subtitle Font Size',
          localizedLabels: <String, String>{'ar': 'حجم خط العنوان الفرعي'},
          type: SettingsFieldType.number,
          defaultValue: 11.0,
        ),
        SettingsFieldDefinition(
          key: 'headerFontSize',
          label: 'Table Header Font Size',
          localizedLabels: <String, String>{'ar': 'حجم خط رأس الجدول'},
          type: SettingsFieldType.number,
          defaultValue: 10.0,
        ),
        SettingsFieldDefinition(
          key: 'bodyFontSize',
          label: 'Body Font Size',
          localizedLabels: <String, String>{'ar': 'حجم خط المحتوى'},
          type: SettingsFieldType.number,
          defaultValue: 9.0,
        ),
        SettingsFieldDefinition(
          key: 'footerFontSize',
          label: 'Footer Font Size',
          localizedLabels: <String, String>{'ar': 'حجم خط التذييل'},
          type: SettingsFieldType.number,
          defaultValue: 8.0,
        ),
        SettingsFieldDefinition(
          key: 'includePageNumbers',
          label: 'Include Page Numbers',
          localizedLabels: <String, String>{'ar': 'إظهار أرقام الصفحات'},
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'includeTimestamp',
          label: 'Include Timestamp',
          localizedLabels: <String, String>{'ar': 'إظهار تاريخ الطباعة'},
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'showGridLines',
          label: 'Show Table Grid Lines',
          localizedLabels: <String, String>{'ar': 'إظهار حدود الجدول'},
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'stripedRows',
          label: 'Striped Table Rows',
          localizedLabels: <String, String>{'ar': 'تظليل الصفوف بالتناوب'},
          type: SettingsFieldType.toggle,
          defaultValue: false,
        ),
        SettingsFieldDefinition(
          key: 'csvFieldDelimiter',
          label: 'CSV Delimiter',
          localizedLabels: <String, String>{'ar': 'فاصل أعمدة CSV'},
          type: SettingsFieldType.select,
          defaultValue: ',',
          options: <String>[',', ';', '\t'],
        ),
        SettingsFieldDefinition(
          key: 'csvAddUtf8Bom',
          label: 'CSV UTF-8 BOM (Excel)',
          localizedLabels: <String, String>{'ar': 'إضافة UTF-8 BOM لملف CSV'},
          type: SettingsFieldType.toggle,
          defaultValue: false,
        ),
        SettingsFieldDefinition(
          key: 'xlsxDefaultSheetName',
          label: 'Excel Default Sheet Name',
          localizedLabels: <String, String>{'ar': 'اسم ورقة Excel الافتراضي'},
          defaultValue: 'Sheet1',
        ),
        SettingsFieldDefinition(
          key: 'jsonPrettyPrint',
          label: 'JSON Pretty Print',
          localizedLabels: <String, String>{'ar': 'تنسيق ملف JSON'},
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'thermalPaperWidth',
          label: 'Thermal Paper Width',
          localizedLabels: <String, String>{'ar': 'عرض ورق الطابعة الحرارية'},
          type: SettingsFieldType.select,
          defaultValue: 'mm80',
          options: <String>['mm58', 'mm80'],
        ),
      ],
    );

/// Registers [documentPrintSettingsSection] and [documentEngineSettingsDescriptor]
/// into [repository].
void registerDocumentPrintSettings(PackageSettingsRepository repository) {
  repository
    ..register(documentEngineSettingsDescriptor)
    ..registerSection(documentPrintSettingsSection);
}

/// Reads the persisted [DocumentEngineSettings] from [repository], or `null`
/// on failure.
DocumentEngineSettings? readDocumentEngineSettings(
  PackageSettingsRepository repository,
) {
  final result = repository.getSettings(documentEngineSettingsDescriptor);
  return switch (result) {
    Ok<DocumentEngineSettings>(:final value) => value,
    Err<DocumentEngineSettings>() => null,
  };
}
