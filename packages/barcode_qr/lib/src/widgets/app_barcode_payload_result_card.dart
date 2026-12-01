import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final meta = _describePayload(payload, isAr: isAr);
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
                  tooltip: isAr ? 'نسخ المحتوى الخام' : 'Copy raw',
                  onPressed: () => unawaited(_copyRaw(context, trimmed, isAr)),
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
                  label: Text(
                    isAr ? 'فتح في المنشئ' : 'Open in Generator',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _copyRaw(BuildContext context, String value, bool isAr) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isAr ? 'تم نسخ المحتوى' : 'Copied to clipboard'),
      ),
    );
  }

  _PayloadMeta _describePayload(BarcodePayload payload, {required bool isAr}) {
    return switch (payload) {
      UrlPayload(:final uri) => _PayloadMeta(
        icon: Icons.link_rounded,
        title: isAr ? 'رابط ويب (URL)' : 'Web URL',
        subtitle: uri.host,
        fields: [
          MapEntry(isAr ? 'الرابط' : 'URL', uri.toString()),
          MapEntry(isAr ? 'البروتوكول' : 'Scheme', uri.scheme.toUpperCase()),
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
          title: isAr ? 'شبكة واي فاي (Wi-Fi)' : 'Wi-Fi Network',
          subtitle: ssid,
          fields: [
            MapEntry(isAr ? 'اسم الشبكة' : 'SSID', ssid),
            MapEntry(isAr ? 'التشفير' : 'Security', encryption),
            MapEntry(isAr ? 'كلمة المرور' : 'Password', password),
            MapEntry(
              isAr ? 'مخفية' : 'Hidden',
              isHidden ? (isAr ? 'نعم' : 'Yes') : (isAr ? 'لا' : 'No'),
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
          title: isAr ? 'بطاقة جهة اتصال (vCard)' : 'Contact Card (vCard)',
          subtitle: name.isNotEmpty ? name : phone,
          fields: [
            MapEntry(isAr ? 'الاسم' : 'Name', name),
            MapEntry(isAr ? 'الهاتف' : 'Phone', phone),
            MapEntry(isAr ? 'البريد' : 'Email', email),
            MapEntry(isAr ? 'الجهة' : 'Organization', organization),
            MapEntry(isAr ? 'الموقع' : 'Website', url),
          ],
        ),
      EmailPayload(:final address, :final subject, :final body) => _PayloadMeta(
        icon: Icons.email_outlined,
        title: isAr ? 'بريد إلكتروني (Email)' : 'Email',
        subtitle: address,
        fields: [
          MapEntry(isAr ? 'إلى' : 'To', address),
          MapEntry(isAr ? 'الموضوع' : 'Subject', subject),
          MapEntry(isAr ? 'النص' : 'Body', body),
        ],
      ),
      PhonePayload(:final number) => _PayloadMeta(
        icon: Icons.phone_outlined,
        title: isAr ? 'رقم هاتف (Phone)' : 'Phone Number',
        subtitle: number,
        fields: [
          MapEntry(isAr ? 'الرقم' : 'Number', number),
        ],
      ),
      SmsPayload(:final number, :final message) => _PayloadMeta(
        icon: Icons.sms_outlined,
        title: isAr ? 'رسالة نصية (SMS)' : 'SMS Message',
        subtitle: number,
        fields: [
          MapEntry(isAr ? 'الرقم' : 'Number', number),
          MapEntry(isAr ? 'الرسالة' : 'Message', message),
        ],
      ),
      GeoPayload(:final latitude, :final longitude) => _PayloadMeta(
        icon: Icons.location_on_outlined,
        title: isAr ? 'موقع جغرافي (Geo)' : 'Geographic Location',
        subtitle: '$latitude, $longitude',
        fields: [
          MapEntry(isAr ? 'خط العرض' : 'Latitude', latitude.toString()),
          MapEntry(isAr ? 'خط الطول' : 'Longitude', longitude.toString()),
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
          title: isAr ? 'فاتورة إلكترونية (ZATCA)' : 'ZATCA E-Invoice (TLV)',
          subtitle: sellerName,
          fields: [
            MapEntry(isAr ? 'اسم البائع' : 'Seller', sellerName),
            MapEntry(isAr ? 'الرقم الضريبي' : 'VAT Number', vatNumber),
            MapEntry(isAr ? 'التاريخ والوقت' : 'Timestamp', timestamp),
            MapEntry(isAr ? 'إجمالي الفاتورة' : 'Total', invoiceTotal),
            MapEntry(isAr ? 'ضريبة القيمة المضافة' : 'VAT', vatTotal),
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
          title: isAr ? 'حدث تقويم (VEVENT)' : 'Calendar Event',
          subtitle: summary,
          fields: [
            MapEntry(isAr ? 'العنوان' : 'Summary', summary),
            MapEntry(isAr ? 'البداية' : 'Start', start),
            MapEntry(isAr ? 'النهاية' : 'End', end),
            MapEntry(isAr ? 'المكان' : 'Location', location),
            MapEntry(isAr ? 'الوصف' : 'Description', description),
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
          title: isAr ? 'باركود سلاسل الإمداد (GS1)' : 'GS1 Supply Chain',
          subtitle: gtin,
          fields: [
            MapEntry('GTIN (01)', gtin),
            MapEntry(isAr ? 'الدفعة (10)' : 'Batch/Lot (10)', batchLot),
            MapEntry(isAr ? 'الانتهاء (17)' : 'Expiry (17)', expiryDate),
            MapEntry(isAr ? 'التسلسلي (21)' : 'Serial (21)', serial),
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
          title: isAr ? 'دفع إلكتروني ($scheme)' : 'Payment ($scheme)',
          subtitle: payee.isNotEmpty ? payee : ibanOrAccount,
          fields: [
            MapEntry(isAr ? 'المستفيد' : 'Payee', payee),
            MapEntry(isAr ? 'الحساب / IBAN' : 'Account / IBAN', ibanOrAccount),
            MapEntry(
              isAr ? 'المبلغ' : 'Amount',
              currency.isNotEmpty && amount.isNotEmpty
                  ? '$amount $currency'
                  : amount,
            ),
            MapEntry(isAr ? 'المرجع' : 'Reference', reference),
          ],
        ),
      TextPayload(:final rawValue) => _PayloadMeta(
        icon: Icons.text_snippet_outlined,
        title: isAr ? 'نص عادي' : 'Plain Text',
        subtitle: '${rawValue.length} ${isAr ? 'حرف' : 'chars'}',
        fields: [
          MapEntry(isAr ? 'المحتوى' : 'Content', rawValue),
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
