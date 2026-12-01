import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/barcode_qr_models.dart';
import '../services/barcode_export_service.dart';
import '../services/barcode_payload_parser.dart';
import 'app_barcode_view.dart';

/// Template types supported by [AppBarcodePayloadBuilderWidget].
enum BarcodePayloadTemplate {
  url,
  wifi,
  vCard,
  zatca,
  calendarEvent,
  email,
  phone,
  sms,
  geo,
}

/// Interactive structured QR payload builder supporting URL, Wi-Fi, vCard,
/// ZATCA TLV, Calendar Event, Email, Phone, SMS, and Geo payloads.
class AppBarcodePayloadBuilderWidget extends StatefulWidget {
  const AppBarcodePayloadBuilderWidget({
    super.key,
    this.initialTemplate = BarcodePayloadTemplate.wifi,
    this.onGenerated,
  });

  final BarcodePayloadTemplate initialTemplate;

  /// Optional callback invoked when the user saves/copies/shares a valid code.
  final void Function(String rawData, BarcodeCodeFormat format)? onGenerated;

  @override
  State<AppBarcodePayloadBuilderWidget> createState() =>
      _AppBarcodePayloadBuilderWidgetState();
}

class _AppBarcodePayloadBuilderWidgetState
    extends State<AppBarcodePayloadBuilderWidget> {
  late BarcodePayloadTemplate _template;
  final GlobalKey _boundaryKey = GlobalKey();

  final _c1 = TextEditingController();
  final _c2 = TextEditingController();
  final _c3 = TextEditingController();
  final _c4 = TextEditingController();
  final _c5 = TextEditingController();
  String _wifiEncryption = 'WPA';
  bool _wifiHidden = false;

  @override
  void initState() {
    super.initState();
    _template = widget.initialTemplate;
  }

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    _c3.dispose();
    _c4.dispose();
    _c5.dispose();
    super.dispose();
  }

  void _switchTemplate(BarcodePayloadTemplate next) {
    if (next == _template) return;
    setState(() {
      _template = next;
      _c1.clear();
      _c2.clear();
      _c3.clear();
      _c4.clear();
      _c5.clear();
      _wifiEncryption = 'WPA';
      _wifiHidden = false;
    });
  }

  String _buildPayload() {
    final v1 = _c1.text.trim();
    final v2 = _c2.text.trim();
    final v3 = _c3.text.trim();
    final v4 = _c4.text.trim();
    final v5 = _c5.text.trim();

    return switch (_template) {
      BarcodePayloadTemplate.url => v1,
      BarcodePayloadTemplate.wifi =>
        v1.isEmpty
            ? ''
            : BarcodePayloadBuilder.wifi(
                ssid: v1,
                password: v2,
                encryption: _wifiEncryption,
                hidden: _wifiHidden,
              ),
      BarcodePayloadTemplate.vCard =>
        v1.isEmpty
            ? ''
            : BarcodePayloadBuilder.vCard(
                name: v1,
                phone: v2,
                email: v3,
                organization: v4,
                url: v5,
              ),
      BarcodePayloadTemplate.zatca =>
        v1.isEmpty || v2.isEmpty
            ? ''
            : BarcodePayloadBuilder.zatca(
                sellerName: v1,
                vatNumber: v2,
                timestamp: v3.isEmpty ? DateTime.now().toIso8601String() : v3,
                invoiceTotal: v4.isEmpty ? '0.00' : v4,
                vatTotal: v5.isEmpty ? '0.00' : v5,
              ),
      BarcodePayloadTemplate.calendarEvent =>
        v1.isEmpty || v2.isEmpty || v3.isEmpty
            ? ''
            : BarcodePayloadBuilder.calendarEvent(
                summary: v1,
                start: v2,
                end: v3,
                location: v4,
                description: v5,
              ),
      BarcodePayloadTemplate.email =>
        v1.isEmpty
            ? ''
            : BarcodePayloadBuilder.email(
                address: v1,
                subject: v2,
                body: v3,
              ),
      BarcodePayloadTemplate.phone =>
        v1.isEmpty ? '' : BarcodePayloadBuilder.phone(v1),
      BarcodePayloadTemplate.sms =>
        v1.isEmpty ? '' : BarcodePayloadBuilder.sms(number: v1, message: v2),
      BarcodePayloadTemplate.geo => () {
        final lat = double.tryParse(v1);
        final lng = double.tryParse(v2);
        if (lat == null || lng == null) return '';
        return BarcodePayloadBuilder.geo(latitude: lat, longitude: lng);
      }(),
    };
  }

  Future<void> _copyPayload(String payload, bool isAr) async {
    await Clipboard.setData(ClipboardData(text: payload));
    widget.onGenerated?.call(payload, BarcodeCodeFormat.qrCode);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isAr ? 'تم نسخ الحمولة' : 'Payload copied'),
      ),
    );
  }

  Future<void> _sharePng(String payload) async {
    try {
      final bytes = await BarcodeExportService.capturePng(_boundaryKey);
      if (bytes == null) return;
      widget.onGenerated?.call(payload, BarcodeCodeFormat.qrCode);
      await BarcodeExportService.sharePng(bytes);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _shareSvg(String payload) async {
    try {
      final svg = BarcodeExportService.toSvg(payload);
      widget.onGenerated?.call(payload, BarcodeCodeFormat.qrCode);
      await BarcodeExportService.shareSvg(svg);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  String _templateLabel(BarcodePayloadTemplate t, bool isAr) => switch (t) {
    BarcodePayloadTemplate.url => isAr ? 'رابط ويب' : 'URL',
    BarcodePayloadTemplate.wifi => isAr ? 'واي فاي' : 'Wi-Fi',
    BarcodePayloadTemplate.vCard => isAr ? 'جهة اتصال' : 'vCard',
    BarcodePayloadTemplate.zatca => isAr ? 'فاتورة زكاة' : 'ZATCA',
    BarcodePayloadTemplate.calendarEvent => isAr ? 'حدث تقويم' : 'Event',
    BarcodePayloadTemplate.email => isAr ? 'بريد' : 'Email',
    BarcodePayloadTemplate.phone => isAr ? 'هاتف' : 'Phone',
    BarcodePayloadTemplate.sms => isAr ? 'رسالة SMS' : 'SMS',
    BarcodePayloadTemplate.geo => isAr ? 'موقع جغرافي' : 'Geo',
  };

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final payload = _buildPayload();
    final isValid =
        payload.isNotEmpty && BarcodeCodeFormat.qrCode.isValidData(payload);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<BarcodePayloadTemplate>(
          initialValue: _template,
          decoration: InputDecoration(
            labelText: isAr ? 'نوع القالب' : 'Payload Template',
          ),
          items: [
            for (final t in BarcodePayloadTemplate.values)
              DropdownMenuItem(
                value: t,
                child: Text(_templateLabel(t, isAr)),
              ),
          ],
          onChanged: (next) {
            if (next != null) _switchTemplate(next);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        ..._buildFields(isAr),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: !isValid
              ? Text(
                  isAr
                      ? 'أكمل الحقول المطلوبة لمعاينة رمز QR'
                      : 'Fill required fields to preview QR code',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : AppQrCodeView(
                  data: payload,
                  boundaryKey: _boundaryKey,
                ),
        ),
        if (isValid) ...[
          const SizedBox(height: AppSpacing.sm),
          SelectableText(
            payload,
            maxLines: 3,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: isValid
                  ? () => unawaited(_copyPayload(payload, isAr))
                  : null,
              icon: const Icon(Icons.copy_outlined, size: AppIconSize.sm),
              label: Text(isAr ? 'نسخ' : 'Copy'),
            ),
            FilledButton.tonalIcon(
              onPressed: isValid ? () => unawaited(_sharePng(payload)) : null,
              icon: const Icon(Icons.image_outlined, size: AppIconSize.sm),
              label: Text(isAr ? 'مشاركة PNG' : 'Share PNG'),
            ),
            FilledButton.tonalIcon(
              onPressed: isValid ? () => unawaited(_shareSvg(payload)) : null,
              icon: const Icon(Icons.code_outlined, size: AppIconSize.sm),
              label: Text(isAr ? 'مشاركة SVG' : 'Share SVG'),
            ),
            if (widget.onGenerated != null)
              FilledButton.icon(
                onPressed: isValid
                    ? () {
                        widget.onGenerated!(payload, BarcodeCodeFormat.qrCode);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr ? 'تم الحفظ في السجل' : 'Saved to history',
                            ),
                          ),
                        );
                      }
                    : null,
                icon: const Icon(Icons.history_outlined, size: AppIconSize.sm),
                label: Text(isAr ? 'حفظ بالسجل' : 'Save'),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildFields(bool isAr) {
    Widget field(
      TextEditingController controller,
      String label, {
      String? hint,
      TextInputType? keyboardType,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label, hintText: hint),
        onChanged: (_) => setState(() {}),
      ),
    );

    return switch (_template) {
      BarcodePayloadTemplate.url => [
        field(
          _c1,
          isAr ? 'الرابط *' : 'URL *',
          hint: 'https://example.com',
          keyboardType: TextInputType.url,
        ),
      ],
      BarcodePayloadTemplate.wifi => [
        field(_c1, isAr ? 'اسم الشبكة (SSID) *' : 'Network SSID *'),
        field(_c2, isAr ? 'كلمة المرور' : 'Password'),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _wifiEncryption,
                decoration: InputDecoration(
                  labelText: isAr ? 'التشفير' : 'Security',
                ),
                items: const [
                  DropdownMenuItem(value: 'WPA', child: Text('WPA/WPA2')),
                  DropdownMenuItem(value: 'WEP', child: Text('WEP')),
                  DropdownMenuItem(value: 'nopass', child: Text('None')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _wifiEncryption = v);
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilterChip(
              label: Text(isAr ? 'شبكة مخفية' : 'Hidden'),
              selected: _wifiHidden,
              onSelected: (v) => setState(() => _wifiHidden = v),
            ),
          ],
        ),
      ],
      BarcodePayloadTemplate.vCard => [
        field(_c1, isAr ? 'الاسم الكامل *' : 'Full Name *'),
        field(
          _c2,
          isAr ? 'رقم الهاتف' : 'Phone',
          keyboardType: TextInputType.phone,
        ),
        field(
          _c3,
          isAr ? 'البريد الإلكتروني' : 'Email',
          keyboardType: TextInputType.emailAddress,
        ),
        field(_c4, isAr ? 'الشركة / الجهة' : 'Organization'),
        field(
          _c5,
          isAr ? 'الموقع الإلكتروني' : 'Website',
          keyboardType: TextInputType.url,
        ),
      ],
      BarcodePayloadTemplate.zatca => [
        field(_c1, isAr ? 'اسم البائع *' : 'Seller Name *'),
        field(
          _c2,
          isAr ? 'الرقم الضريبي (15 رقم) *' : 'VAT Number *',
          keyboardType: TextInputType.number,
        ),
        field(
          _c3,
          isAr ? 'التاريخ والوقت (ISO-8601)' : 'Timestamp (ISO-8601)',
          hint: '2026-12-01T12:00:00Z',
        ),
        field(
          _c4,
          isAr ? 'إجمالي الفاتورة' : 'Invoice Total',
          hint: '115.00',
          keyboardType: TextInputType.number,
        ),
        field(
          _c5,
          isAr ? 'ضريبة القيمة المضافة' : 'VAT Total',
          hint: '15.00',
          keyboardType: TextInputType.number,
        ),
      ],
      BarcodePayloadTemplate.calendarEvent => [
        field(_c1, isAr ? 'عنوان الحدث *' : 'Event Summary *'),
        field(
          _c2,
          isAr ? 'تاريخ البداية *' : 'Start (YYYYMMDDTHHMMSSZ) *',
          hint: '20261215T090000Z',
        ),
        field(
          _c3,
          isAr ? 'تاريخ النهاية *' : 'End (YYYYMMDDTHHMMSSZ) *',
          hint: '20261215T100000Z',
        ),
        field(_c4, isAr ? 'المكان' : 'Location'),
        field(_c5, isAr ? 'الوصف' : 'Description'),
      ],
      BarcodePayloadTemplate.email => [
        field(
          _c1,
          isAr ? 'البريد الإلكتروني *' : 'Email Address *',
          keyboardType: TextInputType.emailAddress,
        ),
        field(_c2, isAr ? 'الموضوع' : 'Subject'),
        field(_c3, isAr ? 'نص الرسالة' : 'Body'),
      ],
      BarcodePayloadTemplate.phone => [
        field(
          _c1,
          isAr ? 'رقم الهاتف *' : 'Phone Number *',
          hint: '+966500000000',
          keyboardType: TextInputType.phone,
        ),
      ],
      BarcodePayloadTemplate.sms => [
        field(
          _c1,
          isAr ? 'رقم الهاتف *' : 'Phone Number *',
          keyboardType: TextInputType.phone,
        ),
        field(_c2, isAr ? 'نص الرسالة' : 'Message'),
      ],
      BarcodePayloadTemplate.geo => [
        field(
          _c1,
          isAr ? 'خط العرض (Latitude) *' : 'Latitude *',
          hint: '24.7136',
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
        ),
        field(
          _c2,
          isAr ? 'خط الطول (Longitude) *' : 'Longitude *',
          hint: '46.6753',
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
        ),
      ],
    };
  }
}
