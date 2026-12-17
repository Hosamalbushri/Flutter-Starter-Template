import 'package:architecture/architecture.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:core_settings/core_settings.dart';
import 'package:feature_stock_count/feature_stock_count.dart';

// ---------------------------------------------------------------------------
// Barcode & Rapid Scan (`barcode_qr`)
// ---------------------------------------------------------------------------

const PackageSettingsDescriptor<BarcodeQrSettings> barcodeQrSettingsDescriptor =
    PackageSettingsDescriptor<BarcodeQrSettings>(
      packageId: 'barcode_qr',
      defaultValue: BarcodeQrSettings(),
      fromJson: BarcodeQrSettings.fromJson,
      toJson: _barcodeSettingsToJson,
    );

Map<String, Object?> _barcodeSettingsToJson(BarcodeQrSettings value) =>
    value.toJson();

const PackageSettingsSection barcodeQrSettingsSection = PackageSettingsSection(
  packageId: 'barcode_qr',
  title: 'Barcode & Rapid Scan',
  localizedTitles: <String, String>{
    'ar': 'إعدادات الباركود والمسح السريع',
  },
  subtitle: 'Rapid scan cooldown, sound beep, haptics, torch, and camera tools',
  localizedSubtitles: <String, String>{
    'ar': 'سرعة المسح الفوري، صوت التنبيه، الاهتزاز، الفلاش، وأدوات الكاميرا',
  },
  fields: <SettingsFieldDefinition>[
    SettingsFieldDefinition(
      key: 'rapidScanCooldownMs',
      label: 'Rapid Scan Cooldown (ms)',
      localizedLabels: <String, String>{
        'ar': 'فترة الانتظار بين مسحتين (مللي ثانية)',
      },
      type: SettingsFieldType.select,
      defaultValue: '600',
      options: <String>['300', '600', '1000', '1500', '2000'],
    ),
    SettingsFieldDefinition(
      key: 'enableHaptics',
      label: 'Vibration Feedback on Scan',
      localizedLabels: <String, String>{'ar': 'تفعيل الاهتزاز عند المسح'},
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
    SettingsFieldDefinition(
      key: 'enableSoundBeep',
      label: 'Beep Sound on Scan',
      localizedLabels: <String, String>{'ar': 'تفعيل صوت التنبيه عند المسح'},
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
    SettingsFieldDefinition(
      key: 'autoStartTorch',
      label: 'Auto-Enable Flashlight',
      localizedLabels: <String, String>{'ar': 'تشغيل الفلاش تلقائياً'},
      type: SettingsFieldType.toggle,
      defaultValue: false,
    ),
    SettingsFieldDefinition(
      key: 'useScanWindow',
      label: 'Restrict to Scan Frame',
      localizedLabels: <String, String>{'ar': 'حصر المسح داخل إطار الكاميرا'},
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
    SettingsFieldDefinition(
      key: 'allowGalleryPick',
      label: 'Allow Picking from Gallery',
      localizedLabels: <String, String>{'ar': 'السماح باختيار صورة من المعرض'},
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
    SettingsFieldDefinition(
      key: 'allowCameraSwitch',
      label: 'Allow Camera Switch',
      localizedLabels: <String, String>{'ar': 'السماح بتبديل الكاميرا'},
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
    SettingsFieldDefinition(
      key: 'enableZoom',
      label: 'Enable Zoom',
      localizedLabels: <String, String>{'ar': 'تفعيل التكبير (Zoom)'},
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
    SettingsFieldDefinition(
      key: 'prefer1DWarehouseFormats',
      label: '1D Warehouse Formats Only (Faster)',
      localizedLabels: <String, String>{
        'ar': 'حصر الكاميرا على باركود المستودعات 1D (أسرع)',
      },
      type: SettingsFieldType.toggle,
      defaultValue: false,
    ),
    SettingsFieldDefinition(
      key: 'enableHardwareScanner',
      label: 'External Hardware / HID Scanner',
      localizedLabels: <String, String>{
        'ar': 'تفعيل أجهزة المسح الخارجية (HID / Bluetooth)',
      },
      type: SettingsFieldType.toggle,
      defaultValue: true,
    ),
  ],
);

void registerBarcodeQrSettings(PackageSettingsRepository repository) {
  repository
    ..register(barcodeQrSettingsDescriptor)
    ..registerSection(barcodeQrSettingsSection);
}

BarcodeQrSettings readBarcodeQrSettings(PackageSettingsRepository repository) {
  final result = repository.getSettings(barcodeQrSettingsDescriptor);
  return switch (result) {
    Ok<BarcodeQrSettings>(:final value) => value,
    Err<BarcodeQrSettings>() => const BarcodeQrSettings(),
  };
}

// ---------------------------------------------------------------------------
// Stock Count (`stock_count`)
// ---------------------------------------------------------------------------

const PackageSettingsDescriptor<StockCountSettings>
stockCountSettingsDescriptor = PackageSettingsDescriptor<StockCountSettings>(
  packageId: 'stock_count',
  defaultValue: StockCountSettings(),
  fromJson: StockCountSettings.fromJson,
  toJson: _stockCountSettingsToJson,
);

Map<String, Object?> _stockCountSettingsToJson(StockCountSettings value) =>
    value.toJson();

const PackageSettingsSection stockCountSettingsSection =
    PackageSettingsSection(
      packageId: 'stock_count',
      title: 'Stock Count & Rapid Scan Behavior',
      localizedTitles: <String, String>{
        'ar': 'إعدادات الجرد المخزني والمسح الفوري',
      },
      subtitle:
          'Unknown barcode handling, rapid scan auto-increment, and default unit',
      localizedSubtitles: <String, String>{
        'ar': 'سلوك الباركود غير الموجود، الزيادة التلقائية، والوحدة الافتراضية',
      },
      fields: <SettingsFieldDefinition>[
        SettingsFieldDefinition(
          key: 'matchedBarcodeBehavior',
          label: 'When Barcode Is Found',
          localizedLabels: <String, String>{
            'ar': 'عند مسح باركود الصنف (في شاشة الجرد)',
          },
          hint: 'increment / open_details',
          localizedHints: <String, String>{
            'ar': 'increment: إضافة +1 للكمية | open_details: فتح بيانات الصنف',
          },
          type: SettingsFieldType.select,
          defaultValue: 'increment',
          options: <String>['increment', 'open_details'],
        ),
        SettingsFieldDefinition(
          key: 'unknownBarcodeBehavior',
          label: 'When Barcode Not Found',
          localizedLabels: <String, String>{
            'ar': 'عند مسح باركود غير موجود',
          },
          hint: 'ask / ignore_toast / ignore_silent / open_add',
          localizedHints: <String, String>{
            'ar':
                'ask: سؤال المستخدم | ignore_toast: تجاهل مع تنبيه | ignore_silent: تجاهل صامت | open_add: فتح الإضافة',
          },
          type: SettingsFieldType.select,
          defaultValue: 'ask',
          options: <String>[
            'ask',
            'ignore_toast',
            'ignore_silent',
            'open_add',
          ],
        ),
        SettingsFieldDefinition(
          key: 'rapidScanAutoIncrement',
          label: 'Auto-Increment (+1) on Rapid Scan',
          localizedLabels: <String, String>{
            'ar': 'زيادة الكمية تلقائياً (+1) عند المسح الفوري',
          },
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'rapidScanDefaultUnit',
          label: 'Rapid Scan Default Unit',
          localizedLabels: <String, String>{
            'ar': 'الوحدة الافتراضية للمسح الفوري',
          },
          hint: 'main / sub / analytical',
          localizedHints: <String, String>{
            'ar': 'main: رئيسية | sub: فرعية | analytical: تحليلية',
          },
          type: SettingsFieldType.select,
          defaultValue: 'main',
          options: <String>['main', 'sub', 'analytical'],
        ),
        SettingsFieldDefinition(
          key: 'allowZeroExpectedItems',
          label: 'Allow Zero Expected Stock Items',
          localizedLabels: <String, String>{
            'ar': 'تفعيل الأصناف ذات الرصيد الصفري',
          },
          hint: 'Show zero-balance tab and import zero-balance items',
          localizedHints: <String, String>{
            'ar': 'إظهار تبويب الأصناف الصفرية والسماح باستيرادها والبحث عنها',
          },
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'allowNegativeExpectedItems',
          label: 'Allow Negative Expected Stock Items',
          localizedLabels: <String, String>{
            'ar': 'تفعيل الأصناف ذات الرصيد السالب',
          },
          hint: 'Show negative-balance tab and import negative-balance items',
          localizedHints: <String, String>{
            'ar': 'إظهار تبويب الأصناف السالبة والسماح باستيرادها والبحث عنها',
          },
          type: SettingsFieldType.toggle,
          defaultValue: true,
        ),
        SettingsFieldDefinition(
          key: 'defaultBlindCountMode',
          label: 'Blind Stock Count Mode (Hide Book Qty)',
          localizedLabels: <String, String>{
            'ar': 'تفعيل الجرد الأعمى (إخفاء الكمية الدفترية)',
          },
          hint: 'Hide book quantities and variances from warehouse counters',
          localizedHints: <String, String>{
            'ar': 'إخفاء أرصدة النظام والفروقات عن الجارد لمنع التلاعب',
          },
          type: SettingsFieldType.toggle,
          defaultValue: false,
        ),
        SettingsFieldDefinition(
          key: 'supervisorPinHash',
          label: 'Supervisor PIN (for Blind Mode Lock)',
          localizedLabels: <String, String>{
            'ar': 'رمز المشرف (لقفل الجرد الأعمى)',
          },
          hint: 'Optional PIN required to reveal book quantities or export variances',
          localizedHints: <String, String>{
            'ar': 'رمز سري يُطلب عند فتح الأرصدة الدفترية أو تصدير الفروقات',
          },
          type: SettingsFieldType.text,
          defaultValue: '',
        ),
      ],
    );

void registerStockCountSettings(PackageSettingsRepository repository) {
  repository
    ..register(stockCountSettingsDescriptor)
    ..registerSection(stockCountSettingsSection);
}

StockCountSettings readStockCountSettings(
  PackageSettingsRepository repository,
) {
  final result = repository.getSettings(stockCountSettingsDescriptor);
  return switch (result) {
    Ok<StockCountSettings>(:final value) => value,
    Err<StockCountSettings>() => const StockCountSettings(),
  };
}
