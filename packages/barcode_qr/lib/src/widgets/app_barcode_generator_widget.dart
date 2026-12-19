import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localization/localization.dart';

import '../models/barcode_qr_models.dart';
import '../services/barcode_export_service.dart';
import 'app_barcode_view.dart';

/// Interactive barcode/QR generator with format selector, live validation,
/// clipboard copy, and SVG/PNG sharing.
class AppBarcodeGeneratorWidget extends StatefulWidget {
  const AppBarcodeGeneratorWidget({
    super.key,
    this.initialData = '',
    this.initialFormat = BarcodeCodeFormat.qrCode,
    this.availableFormats = BarcodeCodeFormat.values,
    this.inputLabel,
    this.formatLabel,
    this.copyLabel,
    this.sharePngLabel,
    this.shareSvgLabel,
    this.emptyHint,
  });

  final String initialData;
  final BarcodeCodeFormat initialFormat;
  final List<BarcodeCodeFormat> availableFormats;
  final String? inputLabel;
  final String? formatLabel;
  final String? copyLabel;
  final String? sharePngLabel;
  final String? shareSvgLabel;
  final String? emptyHint;

  @override
  State<AppBarcodeGeneratorWidget> createState() =>
      _AppBarcodeGeneratorWidgetState();
}

class _AppBarcodeGeneratorWidgetState extends State<AppBarcodeGeneratorWidget> {
  late final TextEditingController _controller;
  late BarcodeCodeFormat _format;
  final GlobalKey _boundaryKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialData);
    _format = widget.initialFormat;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _copyData() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final label = widget.copyLabel ?? l10n?.barcodeQrCopyAction ?? 'Copy';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label: $text')),
    );
  }

  Future<void> _sharePng() async {
    try {
      final bytes = await BarcodeExportService.capturePng(_boundaryKey);
      if (bytes == null) return;
      await BarcodeExportService.sharePng(bytes);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _shareSvg() async {
    final text = _controller.text.trim();
    if (!_format.isValidData(text)) return;
    try {
      final svg = BarcodeExportService.toSvg(text, format: _format);
      await BarcodeExportService.shareSvg(svg);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final data = _controller.text.trim();
    final isValid = _format.isValidData(data);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<BarcodeCodeFormat>(
          initialValue: _format,
          decoration: InputDecoration(
            labelText:
                widget.formatLabel ??
                l10n?.barcodeQrGeneratorFormatLabel ??
                'Format',
          ),
          items: [
            for (final fmt in widget.availableFormats)
              DropdownMenuItem(value: fmt, child: Text(fmt.label)),
          ],
          onChanged: (next) {
            if (next != null) setState(() => _format = next);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _controller,
          decoration: InputDecoration(
            labelText:
                widget.inputLabel ??
                l10n?.barcodeQrGeneratorContentLabel ??
                'Content',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: data.isEmpty
              ? Text(
                  widget.emptyHint ??
                      l10n?.barcodeQrGeneratorEmptyHint ??
                      'Enter content to generate a code.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : AppBarcodeView(
                  data: data,
                  format: _format,
                  boundaryKey: _boundaryKey,
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: data.isEmpty ? null : () => unawaited(_copyData()),
              icon: const Icon(Icons.copy_outlined, size: AppIconSize.sm),
              label: Text(
                widget.copyLabel ?? l10n?.barcodeQrCopyAction ?? 'Copy',
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: isValid ? () => unawaited(_sharePng()) : null,
              icon: const Icon(Icons.image_outlined, size: AppIconSize.sm),
              label: Text(
                widget.sharePngLabel ??
                    l10n?.barcodeQrSharePngAction ??
                    'Share PNG',
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: isValid ? () => unawaited(_shareSvg()) : null,
              icon: const Icon(Icons.code_outlined, size: AppIconSize.sm),
              label: Text(
                widget.shareSvgLabel ??
                    l10n?.barcodeQrShareSvgAction ??
                    'Share SVG',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
