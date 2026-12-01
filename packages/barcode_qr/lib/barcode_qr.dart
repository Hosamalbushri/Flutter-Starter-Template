/// Reusable barcode and QR scanning, generation, parsing, and export package.
library;

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';

import 'src/widgets/app_barcode_qr_hub_screen.dart';

export 'package:barcode/barcode.dart' show BarcodeQRCorrectionLevel;

export 'src/models/barcode_qr_models.dart';
export 'src/services/barcode_export_service.dart';
export 'src/services/barcode_history_store.dart';
export 'src/services/barcode_payload_parser.dart';
export 'src/widgets/app_barcode_batch_scanner_screen.dart';
export 'src/widgets/app_barcode_form_field.dart';
export 'src/widgets/app_barcode_generator_widget.dart';
export 'src/widgets/app_barcode_history_view.dart';
export 'src/widgets/app_barcode_label_sheet_widget.dart';
export 'src/widgets/app_barcode_payload_builder_widget.dart';
export 'src/widgets/app_barcode_payload_result_card.dart';
export 'src/widgets/app_barcode_qr_hub_screen.dart';
export 'src/widgets/app_barcode_scanner_screen.dart';
export 'src/widgets/app_barcode_scanner_view.dart';
export 'src/widgets/app_barcode_view.dart';

/// Hub card + embedded tab contributed by `barcode_qr` to the Workspace Hub.
final FeatureHubEntry barcodeQrHubEntry = FeatureHubEntry(
  id: 'barcode_qr',
  icon: Icons.qr_code_2_rounded,
  titleBuilder: (context) =>
      Localizations.maybeLocaleOf(context)?.languageCode == 'ar'
      ? 'الباركود و QR'
      : 'Barcode & QR',
  subtitleBuilder: (context) =>
      Localizations.maybeLocaleOf(context)?.languageCode == 'ar'
      ? 'مسح، إنشاء، تحليل، وملصقات'
      : 'Scan, generate, inspect & labels',
  contentBuilder: (_) => const AppBarcodeQrHubScreen(),
  order: 50,
);
