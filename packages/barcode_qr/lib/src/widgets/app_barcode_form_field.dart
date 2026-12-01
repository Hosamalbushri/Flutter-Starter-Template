import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../models/barcode_qr_models.dart';
import 'app_barcode_scanner_screen.dart';

/// A [TextFormField] with an integrated barcode/QR scanner button and optional
/// format validation for use in any feature form.
class AppBarcodeFormField extends StatefulWidget {
  const AppBarcodeFormField({
    super.key,
    this.controller,
    this.initialValue,
    this.labelText,
    this.hintText,
    this.validationFormat,
    this.scanConfig = const BarcodeScanConfig(),
    this.validator,
    this.onChanged,
    this.onScanned,
    this.enabled = true,
  }) : assert(
         controller == null || initialValue == null,
         'Cannot provide both a controller and an initialValue.',
       );

  final TextEditingController? controller;
  final String? initialValue;
  final String? labelText;
  final String? hintText;
  final BarcodeCodeFormat? validationFormat;
  final BarcodeScanConfig scanConfig;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<BarcodeScanResult>? onScanned;
  final bool enabled;

  @override
  State<AppBarcodeFormField> createState() => _AppBarcodeFormFieldState();
}

class _AppBarcodeFormFieldState extends State<AppBarcodeFormField> {
  late final TextEditingController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ?? TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _scanCode() async {
    final result = await BarcodeScannerHelper.openScanner(
      context,
      config: widget.scanConfig,
    );
    if (result == null || !mounted) return;
    _controller.text = result.rawValue;
    widget.onChanged?.call(result.rawValue);
    widget.onScanned?.call(result);
  }

  String? _validate(String? value, AppLocalizations? l10n) {
    final customError = widget.validator?.call(value);
    if (customError != null) return customError;

    final fmt = widget.validationFormat;
    final trimmed = value?.trim() ?? '';
    if (fmt != null && trimmed.isNotEmpty && !fmt.isValidData(trimmed)) {
      return l10n?.barcodeQrInvalidData ??
          'Invalid data for selected barcode format.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    return TextFormField(
      controller: _controller,
      enabled: widget.enabled,
      decoration: InputDecoration(
        labelText: widget.labelText,
        hintText: widget.hintText,
        suffixIcon: IconButton(
          tooltip: l10n?.barcodeQrScanFieldTooltip ?? 'Scan barcode or QR code',
          onPressed: widget.enabled ? _scanCode : null,
          icon: const Icon(Icons.qr_code_scanner),
        ),
      ),
      validator: (value) => _validate(value, l10n),
      onChanged: widget.onChanged,
    );
  }
}
