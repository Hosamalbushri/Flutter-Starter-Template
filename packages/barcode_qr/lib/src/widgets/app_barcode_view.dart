import 'package:app_ui/app_ui.dart';
import 'package:barcode/barcode.dart' as bc;
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../models/barcode_qr_models.dart';

/// Design-system-aligned widget for rendering any 1D or 2D barcode/QR code.
class AppBarcodeView extends StatelessWidget {
  const AppBarcodeView({
    super.key,
    required this.data,
    this.format = BarcodeCodeFormat.qrCode,
    this.width,
    this.height,
    this.drawText = true,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.foregroundColor,
    this.backgroundColor,
    this.boundaryKey,
    this.qrErrorLevel = bc.BarcodeQRCorrectionLevel.medium,
    this.invalidDataMessage,
  });

  final String data;
  final BarcodeCodeFormat format;
  final double? width;
  final double? height;
  final bool drawText;
  final EdgeInsetsGeometry padding;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final GlobalKey? boundaryKey;
  final bc.BarcodeQRCorrectionLevel qrErrorLevel;
  final String? invalidDataMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final resolvedInvalidMessage =
        invalidDataMessage ??
        l10n?.barcodeQrInvalidData ??
        'Invalid data for selected barcode format.';
    final resolvedBg = backgroundColor ?? scheme.surface;
    final resolvedFg = foregroundColor ?? scheme.onSurface;
    final defaultWidth = format.is2D ? 200.0 : 260.0;
    final defaultHeight = format.is2D ? 200.0 : 96.0;

    if (!format.isValidData(data)) {
      return Container(
        width: width ?? defaultWidth,
        padding: padding,
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              color: scheme.onErrorContainer,
              size: AppIconSize.md,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                resolvedInvalidMessage,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: BarcodeWidget(
        barcode: format.toBarcode(qrErrorLevel: qrErrorLevel),
        data: data,
        width: width ?? defaultWidth,
        height: height ?? defaultHeight,
        color: resolvedFg,
        backgroundColor: resolvedBg,
        drawText: drawText && !format.is2D,
        style: theme.textTheme.bodySmall?.copyWith(color: resolvedFg),
      ),
    );

    if (boundaryKey != null) {
      content = RepaintBoundary(key: boundaryKey, child: content);
    }
    return content;
  }
}

/// Convenience widget for rendering a QR code with optional center [logo].
class AppQrCodeView extends StatelessWidget {
  const AppQrCodeView({
    super.key,
    required this.data,
    this.size = 200,
    this.errorLevel = bc.BarcodeQRCorrectionLevel.high,
    this.logo,
    this.boundaryKey,
    this.foregroundColor,
    this.backgroundColor,
  });

  final String data;
  final double size;
  final bc.BarcodeQRCorrectionLevel errorLevel;
  final Widget? logo;
  final GlobalKey? boundaryKey;
  final Color? foregroundColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final qr = AppBarcodeView(
      data: data,
      format: BarcodeCodeFormat.qrCode,
      width: size,
      height: size,
      drawText: false,
      qrErrorLevel: errorLevel,
      foregroundColor: foregroundColor,
      backgroundColor: backgroundColor,
    );

    final widget = logo == null
        ? qr
        : Stack(
            alignment: Alignment.center,
            children: [
              qr,
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: backgroundColor ?? scheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: logo,
              ),
            ],
          );

    if (boundaryKey != null) {
      return RepaintBoundary(key: boundaryKey, child: widget);
    }
    return widget;
  }
}
