/// Normalization utilities for Yemeni phone/wallet numbers and Arabic names.
class AccountNormalizer {
  const AccountNormalizer._();

  static final RegExp _multiSpaceRe = RegExp(r'\s+');
  static final RegExp _nonDigitsRe = RegExp(r'[^\d]');

  /// Normalizes a Yemeni phone or wallet number by stripping non-digits and
  /// removing leading `967` / `00967` country codes when a 9-digit `7XXXXXXXX`
  /// number remains (e.g., `967773939279` -> `773939279`).
  static String normalizePhoneOrAccountId(String raw) {
    final digits = raw.replaceAll(_nonDigitsRe, '');
    if (digits.startsWith('00967') && digits.length == 14) {
      return digits.substring(5);
    }
    if (digits.startsWith('967') && digits.length == 12) {
      return digits.substring(3);
    }
    return digits.isEmpty ? raw.trim() : digits;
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
}
