import 'dart:convert';
import 'dart:typed_data';

/// Security-validated typed payload extracted from a scanned barcode or QR.
sealed class BarcodePayload {
  const BarcodePayload(this.rawValue);

  final String rawValue;
}

/// Safe HTTP/HTTPS web URL payload (never `javascript:`, `file:`, or `data:`).
final class UrlPayload extends BarcodePayload {
  const UrlPayload(super.rawValue, {required this.uri});

  final Uri uri;
}

/// Wi-Fi network credentials (`WIFI:T:WPA;S:MyNet;P:Secret;H:false;;`).
final class WifiPayload extends BarcodePayload {
  const WifiPayload(
    super.rawValue, {
    required this.ssid,
    this.password = '',
    this.encryption = 'WPA',
    this.isHidden = false,
  });

  final String ssid;
  final String password;
  final String encryption;
  final bool isHidden;
}

/// Contact card (`BEGIN:VCARD...END:VCARD`).
final class VCardPayload extends BarcodePayload {
  const VCardPayload(
    super.rawValue, {
    this.name = '',
    this.phone = '',
    this.email = '',
    this.organization = '',
    this.url = '',
  });

  final String name;
  final String phone;
  final String email;
  final String organization;
  final String url;
}

/// Email (`mailto:...`).
final class EmailPayload extends BarcodePayload {
  const EmailPayload(
    super.rawValue, {
    required this.address,
    this.subject = '',
    this.body = '',
  });

  final String address;
  final String subject;
  final String body;
}

/// Phone number (`tel:...`).
final class PhonePayload extends BarcodePayload {
  const PhonePayload(super.rawValue, {required this.number});

  final String number;
}

/// SMS message (`smsto:number:message` or `sms:number`).
final class SmsPayload extends BarcodePayload {
  const SmsPayload(
    super.rawValue, {
    required this.number,
    this.message = '',
  });

  final String number;
  final String message;
}

/// Geographic coordinates (`geo:lat,lng`).
final class GeoPayload extends BarcodePayload {
  const GeoPayload(
    super.rawValue, {
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

/// ZATCA e-invoicing TLV Base64 QR payload (Tags 1–5).
final class ZatcaPayload extends BarcodePayload {
  const ZatcaPayload(
    super.rawValue, {
    required this.sellerName,
    required this.vatNumber,
    required this.timestamp,
    required this.invoiceTotal,
    required this.vatTotal,
  });

  final String sellerName;
  final String vatNumber;
  final String timestamp;
  final String invoiceTotal;
  final String vatTotal;
}

/// Calendar event (`BEGIN:VEVENT...END:VEVENT`).
final class CalendarEventPayload extends BarcodePayload {
  const CalendarEventPayload(
    super.rawValue, {
    this.summary = '',
    this.location = '',
    this.start = '',
    this.end = '',
    this.description = '',
  });

  final String summary;
  final String location;
  final String start;
  final String end;
  final String description;
}

/// GS1-128 / retail supply-chain barcode payload.
final class Gs1Payload extends BarcodePayload {
  const Gs1Payload(
    super.rawValue, {
    this.gtin = '',
    this.batchLot = '',
    this.expiryDate = '',
    this.serial = '',
    this.quantity,
  });

  final String gtin;
  final String batchLot;
  final String expiryDate;
  final String serial;
  final int? quantity;
}

/// Payment QR payload (EPC / UPI / IBAN).
final class PaymentPayload extends BarcodePayload {
  const PaymentPayload(
    super.rawValue, {
    required this.scheme,
    this.payee = '',
    this.ibanOrAccount = '',
    this.amount = '',
    this.currency = '',
    this.reference = '',
  });

  final String scheme;
  final String payee;
  final String ibanOrAccount;
  final String amount;
  final String currency;
  final String reference;
}

/// Plain text or product barcode digits.
final class TextPayload extends BarcodePayload {
  const TextPayload(super.rawValue);
}

/// Parses raw barcode/QR content into a typed [BarcodePayload] and rejects
/// unsafe URI schemes (`javascript:`, `file:`, `data:`, embedded credentials).
abstract final class BarcodePayloadParser {
  /// Returns `true` only when [raw] is a valid `http://` or `https://` URL
  /// with a non-empty host and no embedded userinfo.
  static bool isSafeWebUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    final scheme = uri?.scheme.toLowerCase();
    return uri != null &&
        (scheme == 'http' || scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  /// Returns `true` when [raw] is a safe phone number (digits, `+`, spaces,
  /// dashes, parentheses — never `*` or `#` USSD/MMI codes).
  static bool isSafePhoneNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.contains('*') || trimmed.contains('#')) {
      return false;
    }
    return RegExp(r'^\+?[0-9\s\-().]{3,24}$').hasMatch(trimmed);
  }

  static bool _isFastPlainCode(String trimmed) {
    final len = trimmed.length;
    if (len == 0 || len > 24) return false;
    // Potential GS1-128 numeric string starting with AI (01).
    if (len >= 16 &&
        trimmed.codeUnitAt(0) == 0x30 &&
        trimmed.codeUnitAt(1) == 0x31) {
      return false;
    }
    for (var i = 0; i < len; i++) {
      final c = trimmed.codeUnitAt(i);
      // Reject whitespace, ':', '/', '(', ']', GS (\x1D), '=', '+'
      if (c <= 0x20 ||
          c == 0x3A ||
          c == 0x2F ||
          c == 0x28 ||
          c == 0x5D ||
          c == 0x3D ||
          c == 0x2B) {
        return false;
      }
    }
    return true;
  }

  /// Parses [raw] into its corresponding [BarcodePayload].
  static BarcodePayload parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return TextPayload(raw);

    // O(N) fast path for simple warehouse/retail SKUs and 1D barcodes
    // (EAN-13, EAN-8, UPC-A, Code-128) without regex/Base64/URI overhead.
    if (_isFastPlainCode(trimmed)) {
      return TextPayload(trimmed);
    }

    final upper = trimmed.toUpperCase();
    if (upper.startsWith('WIFI:')) {
      return _parseWifi(trimmed);
    }
    if (upper.startsWith('BEGIN:VCARD')) {
      return _parseVCard(trimmed);
    }
    if (upper.startsWith('MAILTO:')) {
      return _parseEmail(trimmed);
    }
    if (upper.startsWith('TEL:')) {
      final number = trimmed.substring(4).trim();
      if (isSafePhoneNumber(number)) {
        return PhonePayload(trimmed, number: number);
      }
    }
    if (upper.startsWith('SMSTO:') || upper.startsWith('SMS:')) {
      final sms = _parseSms(trimmed);
      if (isSafePhoneNumber(sms.number)) return sms;
    }
    if (upper.startsWith('GEO:')) {
      final parsedGeo = _parseGeo(trimmed);
      if (parsedGeo != null) return parsedGeo;
    }
    if (upper.startsWith('BEGIN:VEVENT')) {
      return _parseCalendarEvent(trimmed);
    }
    if (upper.startsWith('BCD\n') ||
        upper.startsWith('BCD\r\n') ||
        upper.startsWith('UPI://PAY')) {
      final payment = _parsePayment(trimmed);
      if (payment != null) return payment;
    }
    if (trimmed.contains('(01)') ||
        trimmed.startsWith(']C1') ||
        trimmed.startsWith(']d2') ||
        trimmed.startsWith(']Q3') ||
        trimmed.contains('\x1D') ||
        (trimmed.startsWith('01') && trimmed.length >= 16)) {
      final gs1 = _parseGs1(trimmed);
      if (gs1 != null) return gs1;
    }
    if (trimmed.length >= 24 && trimmed.length % 4 == 0) {
      final zatca = _tryParseZatca(trimmed);
      if (zatca != null) return zatca;
    }

    if (isSafeWebUrl(trimmed)) {
      return UrlPayload(trimmed, uri: Uri.parse(trimmed));
    }

    return TextPayload(trimmed);
  }

  static WifiPayload _parseWifi(String raw) {
    final body = raw.substring(5);
    var ssid = '';
    var password = '';
    var encryption = 'nopass';
    var hidden = false;

    for (final part in body.split(RegExp(r'(?<!\\);'))) {
      if (part.startsWith('S:')) ssid = _unescapeWifi(part.substring(2));
      if (part.startsWith('P:')) password = _unescapeWifi(part.substring(2));
      if (part.startsWith('T:')) encryption = part.substring(2);
      if (part.startsWith('H:')) {
        hidden = part.substring(2).toLowerCase() == 'true';
      }
    }
    return WifiPayload(
      raw,
      ssid: ssid,
      password: password,
      encryption: encryption,
      isHidden: hidden,
    );
  }

  static String _unescapeWifi(String value) => value
      .replaceAll(r'\;', ';')
      .replaceAll(r'\:', ':')
      .replaceAll(r'\"', '"')
      .replaceAll(r'\\', r'\');

  static VCardPayload _parseVCard(String raw) {
    var name = '';
    var phone = '';
    var email = '';
    var org = '';
    var url = '';

    for (final line in raw.split(RegExp(r'\r?\n'))) {
      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final key = line.substring(0, colonIdx).toUpperCase().split(';').first;
      final val = line.substring(colonIdx + 1).trim();
      switch (key) {
        case 'FN':
          name = val;
        case 'TEL':
          if (phone.isEmpty) phone = val;
        case 'EMAIL':
          if (email.isEmpty) email = val;
        case 'ORG':
          org = val;
        case 'URL':
          if (isSafeWebUrl(val)) url = val;
      }
    }
    return VCardPayload(
      raw,
      name: name,
      phone: phone,
      email: email,
      organization: org,
      url: url,
    );
  }

  static EmailPayload _parseEmail(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null) return EmailPayload(raw, address: raw.substring(7));
    return EmailPayload(
      raw,
      address: uri.path,
      subject: uri.queryParameters['subject'] ?? '',
      body: uri.queryParameters['body'] ?? '',
    );
  }

  static SmsPayload _parseSms(String raw) {
    final prefixLen = raw.toUpperCase().startsWith('SMSTO:') ? 6 : 4;
    final rest = raw.substring(prefixLen);
    final idx = rest.indexOf(':');
    if (idx < 0) return SmsPayload(raw, number: rest.trim());
    return SmsPayload(
      raw,
      number: rest.substring(0, idx).trim(),
      message: rest.substring(idx + 1),
    );
  }

  static GeoPayload? _parseGeo(String raw) {
    final coords = raw.substring(4).split('?').first.split(',');
    if (coords.length < 2) return null;
    final lat = double.tryParse(coords[0].trim());
    final lng = double.tryParse(coords[1].trim());
    if (lat == null || lng == null) return null;
    return GeoPayload(raw, latitude: lat, longitude: lng);
  }

  static CalendarEventPayload _parseCalendarEvent(String raw) {
    var summary = '';
    var location = '';
    var start = '';
    var end = '';
    var description = '';
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).toUpperCase().split(';').first;
      final val = line.substring(idx + 1).trim();
      switch (key) {
        case 'SUMMARY':
          summary = val;
        case 'LOCATION':
          location = val;
        case 'DTSTART':
          start = val;
        case 'DTEND':
          end = val;
        case 'DESCRIPTION':
          description = val;
      }
    }
    return CalendarEventPayload(
      raw,
      summary: summary,
      location: location,
      start: start,
      end: end,
      description: description,
    );
  }

  static Gs1Payload? _parseGs1(String raw) {
    var gtin = '';
    var batchLot = '';
    var expiryDate = '';
    var serial = '';
    int? quantity;

    void assignAi(String? ai, String val) {
      switch (ai) {
        case '01' || '02':
          if (gtin.isEmpty) gtin = val;
        case '10':
          batchLot = val;
        case '17':
          expiryDate = val;
        case '21':
          serial = val;
        case '30' || '37':
          quantity = int.tryParse(val);
      }
    }

    final parenMatches = RegExp(r'\((\d{2,4})\)([^\(]+)').allMatches(raw);
    if (parenMatches.isNotEmpty) {
      for (final m in parenMatches) {
        assignAi(m.group(1), m.group(2)?.trim() ?? '');
      }
    } else {
      // Raw GS1-128 / DataMatrix (optional symbology prefix `]C1` / `]d2` and
      // FNC1 `\x1D` group separators).
      var s = raw;
      if (s.startsWith(']C1') || s.startsWith(']d2') || s.startsWith(']Q3')) {
        s = s.substring(3);
      }
      const fixedLengths = <String, int>{
        '01': 14,
        '02': 14,
        '11': 6,
        '13': 6,
        '15': 6,
        '17': 6,
      };
      var idx = 0;
      var parsedAny = false;
      while (idx + 2 <= s.length) {
        if (s.codeUnitAt(idx) == 0x1D) {
          idx++;
          continue;
        }
        final ai = s.substring(idx, idx + 2);
        final fixedLen = fixedLengths[ai];
        if (fixedLen != null) {
          if (idx + 2 + fixedLen > s.length) break;
          final val = s.substring(idx + 2, idx + 2 + fixedLen);
          if (!RegExp(r'^\d+$').hasMatch(val)) break;
          assignAi(ai, val);
          parsedAny = true;
          idx += 2 + fixedLen;
        } else if (ai == '10' || ai == '21' || ai == '30' || ai == '37') {
          final gsIdx = s.indexOf('\x1D', idx + 2);
          final end = gsIdx == -1 ? s.length : gsIdx;
          final val = s.substring(idx + 2, end).trim();
          if (val.isEmpty) break;
          assignAi(ai, val);
          parsedAny = true;
          idx = gsIdx == -1 ? s.length : gsIdx + 1;
        } else {
          break;
        }
      }
      // Require either a valid 14-digit GTIN or at least two AIs to avoid
      // misclassifying plain numeric EAN-13/Code128 barcodes.
      if (!parsedAny || (gtin.isEmpty && batchLot.isEmpty)) return null;
      if (gtin.isEmpty && !raw.contains('\x1D') && !raw.startsWith(']')) {
        return null;
      }
    }

    if (gtin.isEmpty &&
        batchLot.isEmpty &&
        expiryDate.isEmpty &&
        serial.isEmpty &&
        quantity == null) {
      return null;
    }
    return Gs1Payload(
      raw,
      gtin: gtin,
      batchLot: batchLot,
      expiryDate: expiryDate,
      serial: serial,
      quantity: quantity,
    );
  }

  static PaymentPayload? _parsePayment(String raw) {
    if (raw.toUpperCase().startsWith('UPI://PAY')) {
      final uri = Uri.tryParse(raw);
      if (uri == null) return null;
      return PaymentPayload(
        raw,
        scheme: 'UPI',
        payee: uri.queryParameters['pn'] ?? '',
        ibanOrAccount: uri.queryParameters['pa'] ?? '',
        amount: uri.queryParameters['am'] ?? '',
        currency: uri.queryParameters['cu'] ?? 'INR',
        reference: uri.queryParameters['tr'] ?? '',
      );
    }
    final lines = raw.split(RegExp(r'\r?\n'));
    if (lines.length < 8 || lines.first.trim() != 'BCD') return null;
    return PaymentPayload(
      raw,
      scheme: 'EPC',
      payee: lines[5].trim(),
      ibanOrAccount: lines[6].trim(),
      amount: lines[7].trim(),
      reference: lines.length > 9 ? lines[9].trim() : '',
    );
  }

  static ZatcaPayload? _tryParseZatca(String raw) {
    final tags = ZatcaTlvCodec.decode(raw);
    if (tags == null) return null;
    final seller = tags[1];
    final vat = tags[2];
    final ts = tags[3];
    final total = tags[4];
    final vatTotal = tags[5];
    if (seller == null ||
        seller.isEmpty ||
        vat == null ||
        vat.isEmpty ||
        ts == null ||
        total == null ||
        vatTotal == null) {
      return null;
    }
    return ZatcaPayload(
      raw,
      sellerName: seller,
      vatNumber: vat,
      timestamp: ts,
      invoiceTotal: total,
      vatTotal: vatTotal,
    );
  }
}

/// Encodes and decodes ZATCA Tag-Length-Value (TLV) Base64 QR payloads.
abstract final class ZatcaTlvCodec {
  static String encode({
    required String sellerName,
    required String vatNumber,
    required String timestamp,
    required String invoiceTotal,
    required String vatTotal,
  }) {
    final builder = BytesBuilder(copy: false);
    void writeTag(int tag, String value) {
      final bytes = utf8.encode(value);
      if (bytes.length > 255) {
        throw ArgumentError.value(
          value,
          'tag $tag',
          'Value exceeds maximum TLV length of 255 UTF-8 bytes.',
        );
      }
      builder
        ..addByte(tag)
        ..addByte(bytes.length)
        ..add(bytes);
    }

    writeTag(1, sellerName);
    writeTag(2, vatNumber);
    writeTag(3, timestamp);
    writeTag(4, invoiceTotal);
    writeTag(5, vatTotal);
    return base64.encode(builder.toBytes());
  }

  static Map<int, String>? decode(String base64Input) {
    try {
      final bytes = base64.decode(base64Input.trim());
      if (bytes.length < 6) return null;
      final result = <int, String>{};
      var offset = 0;
      while (offset < bytes.length) {
        if (offset + 2 > bytes.length) return null;
        final tag = bytes[offset];
        final length = bytes[offset + 1];
        offset += 2;
        if (offset + length > bytes.length) return null;
        result[tag] = utf8.decode(bytes.sublist(offset, offset + length));
        offset += length;
      }
      return result.isEmpty ? null : result;
    } on Object catch (_) {
      return null;
    }
  }
}

/// Builds standard-compliant QR payload strings.
abstract final class BarcodePayloadBuilder {
  /// Builds a `WIFI:` QR payload string.
  static String wifi({
    required String ssid,
    String password = '',
    String encryption = 'WPA',
    bool hidden = false,
  }) {
    String escape(String v) => v
        .replaceAll(r'\', r'\\')
        .replaceAll(';', r'\;')
        .replaceAll(':', r'\:')
        .replaceAll('"', r'\"');
    return 'WIFI:T:$encryption;S:${escape(ssid)};P:${escape(password)};'
        'H:${hidden ? 'true' : 'false'};;';
  }

  static String _stripLineBreaks(String value) =>
      value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

  /// Builds a vCard 3.0 QR payload string.
  static String vCard({
    required String name,
    String phone = '',
    String email = '',
    String organization = '',
    String url = '',
  }) {
    final safeName = _stripLineBreaks(name);
    final safeOrg = _stripLineBreaks(organization);
    final safePhone = _stripLineBreaks(phone);
    final safeEmail = _stripLineBreaks(email);
    final safeUrl = _stripLineBreaks(url);
    final buffer = StringBuffer()
      ..writeln('BEGIN:VCARD')
      ..writeln('VERSION:3.0')
      ..writeln('FN:$safeName');
    if (safeOrg.isNotEmpty) buffer.writeln('ORG:$safeOrg');
    if (safePhone.isNotEmpty) buffer.writeln('TEL:$safePhone');
    if (safeEmail.isNotEmpty) buffer.writeln('EMAIL:$safeEmail');
    if (safeUrl.isNotEmpty) buffer.writeln('URL:$safeUrl');
    buffer.write('END:VCARD');
    return buffer.toString();
  }

  /// Builds a `mailto:` QR payload string.
  static String email({
    required String address,
    String subject = '',
    String body = '',
  }) => Uri(
    scheme: 'mailto',
    path: address,
    queryParameters: {
      if (subject.isNotEmpty) 'subject': subject,
      if (body.isNotEmpty) 'body': body,
    },
  ).toString();

  /// Builds a `tel:` QR payload string.
  static String phone(String number) => 'tel:${number.trim()}';

  /// Builds an `SMSTO:` QR payload string.
  static String sms({required String number, String message = ''}) =>
      message.isEmpty
      ? 'SMSTO:${number.trim()}'
      : 'SMSTO:${number.trim()}:$message';

  /// Builds a `geo:` QR payload string.
  static String geo({required double latitude, required double longitude}) =>
      'geo:$latitude,$longitude';

  /// Builds a ZATCA e-invoicing TLV Base64 QR payload string.
  static String zatca({
    required String sellerName,
    required String vatNumber,
    required String timestamp,
    required String invoiceTotal,
    required String vatTotal,
  }) => ZatcaTlvCodec.encode(
    sellerName: sellerName,
    vatNumber: vatNumber,
    timestamp: timestamp,
    invoiceTotal: invoiceTotal,
    vatTotal: vatTotal,
  );

  /// Builds a `BEGIN:VEVENT` calendar QR payload string.
  static String calendarEvent({
    required String summary,
    required String start,
    required String end,
    String location = '',
    String description = '',
  }) {
    final safeSummary = _stripLineBreaks(summary);
    final safeStart = _stripLineBreaks(start);
    final safeEnd = _stripLineBreaks(end);
    final safeLocation = _stripLineBreaks(location);
    final safeDescription = _stripLineBreaks(description);
    final buffer = StringBuffer()
      ..writeln('BEGIN:VEVENT')
      ..writeln('SUMMARY:$safeSummary')
      ..writeln('DTSTART:$safeStart')
      ..writeln('DTEND:$safeEnd');
    if (safeLocation.isNotEmpty) buffer.writeln('LOCATION:$safeLocation');
    if (safeDescription.isNotEmpty) {
      buffer.writeln('DESCRIPTION:$safeDescription');
    }
    buffer.write('END:VEVENT');
    return buffer.toString();
  }
}
