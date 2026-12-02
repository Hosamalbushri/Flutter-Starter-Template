import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localization/localization.dart';

import '../services/barcode_payload_parser.dart';

/// Displays a structured breakdown of any raw barcode/QR payload parsed via
/// [BarcodePayloadParser.parse].
class AppBarcodePayloadResultCard extends StatelessWidget {
  const AppBarcodePayloadResultCard({
    required this.rawValue,
    super.key,
    this.onUseInGenerator,
  });

  /// Raw string decoded from a scanner or pasted by the user.
  final String rawValue;

  /// Optional callback when the user taps "Open in Generator".
  final ValueChanged<String>? onUseInGenerator;

  @override
  Widget build(BuildContext context) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      return const SizedBox.shrink();
    }

    final payload = BarcodePayloadParser.parse(trimmed);
    final l10n = context.l10n;
    final meta = _describePayload(payload, l10n: l10n);
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: Icon(meta.icon, size: AppIconSize.sm),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meta.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        meta.subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.barcodeQrCopyAction,
                  onPressed: () => unawaited(_copyRaw(context, trimmed)),
                  icon: const Icon(Icons.copy_outlined, size: AppIconSize.sm),
                ),
              ],
            ),
            if (meta.fields.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in meta.fields)
                if (entry.value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 112,
                          child: Text(
                            entry.key,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: SelectableText(
                            entry.value,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
            if (onUseInGenerator != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.tonalIcon(
                  onPressed: () => onUseInGenerator!(trimmed),
                  icon: const Icon(
                    Icons.qr_code_2_outlined,
                    size: AppIconSize.sm,
                  ),
                  label: Text(l10n.barcodeQrOpenInGenerator),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _copyRaw(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.barcodeQrCopiedClipboardSnack),
      ),
    );
  }

  _PayloadMeta _describePayload(
    BarcodePayload payload, {
    required AppLocalizations l10n,
  }) {
    return switch (payload) {
      UrlPayload(:final uri) => _PayloadMeta(
        icon: Icons.link_rounded,
        title: l10n.barcodeQrPayloadUrlTitle,
        subtitle: uri.host,
        fields: [
          MapEntry(l10n.barcodeQrPayloadUrlField, uri.toString()),
          MapEntry(l10n.barcodeQrPayloadSchemeField, uri.scheme.toUpperCase()),
        ],
      ),
      WifiPayload(
        :final ssid,
        :final password,
        :final encryption,
        :final isHidden,
      ) =>
        _PayloadMeta(
          icon: Icons.wifi_rounded,
          title: l10n.barcodeQrPayloadWifiTitle,
          subtitle: ssid,
          fields: [
            MapEntry(l10n.barcodeQrPayloadSsidField, ssid),
            MapEntry(l10n.barcodeQrFieldSecurity, encryption),
            MapEntry(l10n.barcodeQrFieldPassword, password),
            MapEntry(
              l10n.barcodeQrFieldHidden,
              isHidden ? l10n.barcodeQrYes : l10n.barcodeQrNo,
            ),
          ],
        ),
      VCardPayload(
        :final name,
        :final phone,
        :final email,
        :final organization,
        :final url,
      ) =>
        _PayloadMeta(
          icon: Icons.contact_page_outlined,
          title: l10n.barcodeQrPayloadVCardTitle,
          subtitle: name.isNotEmpty ? name : phone,
          fields: [
            MapEntry(l10n.barcodeQrPayloadNameField, name),
            MapEntry(l10n.barcodeQrTemplatePhone, phone),
            MapEntry(l10n.barcodeQrTemplateEmail, email),
            MapEntry(l10n.barcodeQrFieldOrganization, organization),
            MapEntry(l10n.barcodeQrFieldWebsite, url),
          ],
        ),
      EmailPayload(:final address, :final subject, :final body) => _PayloadMeta(
        icon: Icons.email_outlined,
        title: l10n.barcodeQrPayloadEmailTitle,
        subtitle: address,
        fields: [
          MapEntry(l10n.barcodeQrPayloadToField, address),
          MapEntry(l10n.barcodeQrFieldSubject, subject),
          MapEntry(l10n.barcodeQrFieldBody, body),
        ],
      ),
      PhonePayload(:final number) => _PayloadMeta(
        icon: Icons.phone_outlined,
        title: l10n.barcodeQrPayloadPhoneTitle,
        subtitle: number,
        fields: [
          MapEntry(l10n.barcodeQrPayloadNumberField, number),
        ],
      ),
      SmsPayload(:final number, :final message) => _PayloadMeta(
        icon: Icons.sms_outlined,
        title: l10n.barcodeQrPayloadSmsTitle,
        subtitle: number,
        fields: [
          MapEntry(l10n.barcodeQrPayloadNumberField, number),
          MapEntry(l10n.barcodeQrFieldMessage, message),
        ],
      ),
      GeoPayload(:final latitude, :final longitude) => _PayloadMeta(
        icon: Icons.location_on_outlined,
        title: l10n.barcodeQrPayloadGeoTitle,
        subtitle: '$latitude, $longitude',
        fields: [
          MapEntry(l10n.barcodeQrPayloadLatitudeField, latitude.toString()),
          MapEntry(l10n.barcodeQrPayloadLongitudeField, longitude.toString()),
        ],
      ),
      ZatcaPayload(
        :final sellerName,
        :final vatNumber,
        :final timestamp,
        :final invoiceTotal,
        :final vatTotal,
      ) =>
        _PayloadMeta(
          icon: Icons.receipt_long_outlined,
          title: l10n.barcodeQrPayloadZatcaTitle,
          subtitle: sellerName,
          fields: [
            MapEntry(l10n.barcodeQrPayloadSellerField, sellerName),
            MapEntry(l10n.barcodeQrPayloadVatNumberField, vatNumber),
            MapEntry(l10n.barcodeQrPayloadTimestampField, timestamp),
            MapEntry(l10n.barcodeQrPayloadTotalField, invoiceTotal),
            MapEntry(l10n.barcodeQrPayloadVatField, vatTotal),
          ],
        ),
      CalendarEventPayload(
        :final summary,
        :final location,
        :final start,
        :final end,
        :final description,
      ) =>
        _PayloadMeta(
          icon: Icons.event_outlined,
          title: l10n.barcodeQrPayloadCalendarTitle,
          subtitle: summary,
          fields: [
            MapEntry(l10n.barcodeQrPayloadSummaryField, summary),
            MapEntry(l10n.barcodeQrPayloadStartField, start),
            MapEntry(l10n.barcodeQrPayloadEndField, end),
            MapEntry(l10n.barcodeQrFieldLocation, location),
            MapEntry(l10n.barcodeQrFieldDescription, description),
          ],
        ),
      Gs1Payload(
        :final gtin,
        :final batchLot,
        :final expiryDate,
        :final serial,
      ) =>
        _PayloadMeta(
          icon: Icons.inventory_2_outlined,
          title: l10n.barcodeQrPayloadGs1Title,
          subtitle: gtin,
          fields: [
            MapEntry('GTIN (01)', gtin),
            MapEntry(l10n.barcodeQrPayloadBatchField, batchLot),
            MapEntry(l10n.barcodeQrPayloadExpiryField, expiryDate),
            MapEntry(l10n.barcodeQrPayloadSerialField, serial),
          ],
        ),
      PaymentPayload(
        :final scheme,
        :final payee,
        :final ibanOrAccount,
        :final amount,
        :final currency,
        :final reference,
      ) =>
        _PayloadMeta(
          icon: Icons.payments_outlined,
          title: l10n.barcodeQrPayloadPaymentTitle(scheme),
          subtitle: payee.isNotEmpty ? payee : ibanOrAccount,
          fields: [
            MapEntry(l10n.barcodeQrPayloadPayeeField, payee),
            MapEntry(l10n.barcodeQrPayloadAccountField, ibanOrAccount),
            MapEntry(
              l10n.barcodeQrPayloadAmountField,
              currency.isNotEmpty && amount.isNotEmpty
                  ? '$amount $currency'
                  : amount,
            ),
            MapEntry(l10n.barcodeQrPayloadReferenceField, reference),
          ],
        ),
      TextPayload(:final rawValue) => _PayloadMeta(
        icon: Icons.text_snippet_outlined,
        title: l10n.barcodeQrPayloadPlainTextTitle,
        subtitle: l10n.barcodeQrPayloadCharCount(rawValue.length),
        fields: [
          MapEntry(l10n.barcodeQrGeneratorContentLabel, rawValue),
        ],
      ),
    };
  }
}

class _PayloadMeta {
  const _PayloadMeta({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.fields,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<MapEntry<String, String>> fields;
}
