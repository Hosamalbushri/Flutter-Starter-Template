/// Normalization utilities for Yemeni phone/wallet numbers and Arabic names.
class AccountNormalizer {
  const AccountNormalizer._();

  static final RegExp _multiSpaceRe = RegExp(r'\s+');
  static final RegExp _nonDigitsRe = RegExp(r'[^\d]');

  /// Converts Arabic-Indic (`٠-٩`) and Extended Arabic-Indic (`۰-۹`) digits
  /// to ASCII `0-9`.
  static String normalizeDigits(String raw) {
    if (raw.isEmpty) return raw;
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(0x0030 + (rune - 0x0660));
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(0x0030 + (rune - 0x06F0));
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Normalizes a Yemeni phone or wallet number by converting Arabic digits,
  /// stripping non-digits, removing leading `967` / `00967` country codes, and
  /// stripping a leading local `0` on 10-digit `07XXXXXXXX` numbers.
  static String normalizePhoneOrAccountId(String raw) {
    final ascii = normalizeDigits(raw);
    final digits = ascii.replaceAll(_nonDigitsRe, '');
    if (digits.startsWith('00967') && digits.length == 14) {
      return digits.substring(5);
    }
    if (digits.startsWith('967') && digits.length == 12) {
      return digits.substring(3);
    }
    if (digits.startsWith('07') && digits.length == 10) {
      return digits.substring(1);
    }
    return digits.isEmpty ? ascii.trim() : digits;
  }

  /// Normalizes a POS/point identifier by converting Arabic digits and
  /// stripping whitespace.
  static String normalizePointId(String raw) =>
      normalizeDigits(raw).replaceAll(_multiSpaceRe, '').trim();

  /// Normalizes common currency labels and ISO codes to canonical names so
  /// slightly different spellings (e.g. `ريال يمنى` vs `ريال يمني`, `USD` vs
  /// `دولار أمريكي`) do not split one account's ledger into separate balances.
  static String normalizeCurrency(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final upper = trimmed.toUpperCase();
    if (upper == 'YER') return 'ريال يمني';
    if (upper == 'SAR') return 'ريال سعودي';
    if (upper == 'USD') return 'دولار أمريكي';

    final norm = normalizeArabicText(trimmed);
    if (norm == 'ريال يمني' || norm == 'يمني') return 'ريال يمني';
    if (norm == 'ريال سعودي' || norm == 'سعودي') return 'ريال سعودي';
    if (norm == 'دولار' || norm == 'دولار امريكي' || norm == 'دولار أمريكي') {
      return 'دولار أمريكي';
    }
    return trimmed;
  }

  /// Normalizes Arabic text for stable matching (unifies Alef variants,
  /// Alef Maksura -> Ya, Ta Marbuta -> Ha, removes tatweel/diacritics, collapses spaces).
  static String normalizeArabicText(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return '';

    text = text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('\u0640', ''); // tatweel

    // Strip Arabic tashkeel (harakat) U+064B..U+065F
    text = text.replaceAll(RegExp(r'[\u064B-\u065F]'), '');
    return text.replaceAll(_multiSpaceRe, ' ').trim();
  }

  /// Returns `true` if [name] is empty, a placeholder like `-`, or masked with `*` or `X`.
  static bool isMaskedOrEmptyName(String? name) {
    if (name == null) return true;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == '-') return true;
    if (trimmed.contains('*')) return true;
    // Detect masked Latin patterns such as `XXXX XXXXXXX`
    if (RegExp(r'^[Xx\s]+$').hasMatch(trimmed)) return true;
    return false;
  }

  /// Cleans whitespace from a display name while preserving its original Arabic characters.
  static String cleanDisplayName(String raw) =>
      raw.trim().replaceAll(_multiSpaceRe, ' ');

  /// Formats a monetary amount without truncating fractional minor units
  /// (e.g., `10000.0` -> `'10000'`, `12.75` -> `'12.75'`).
  static String formatAmount(double value) {
    final minor = (value * 100).round();
    if (minor % 100 == 0) {
      return (minor ~/ 100).toString();
    }
    return (minor / 100.0).toStringAsFixed(2);
  }
}
