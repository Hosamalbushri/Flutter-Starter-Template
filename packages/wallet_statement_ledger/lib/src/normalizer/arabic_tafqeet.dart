import 'account_normalizer.dart';

/// Converts numeric monetary amounts into formal Arabic words (Tafqeet).
class ArabicTafqeet {
  ArabicTafqeet._();

  static const _ones = [
    '',
    'واحد',
    'اثنان',
    'ثلاثة',
    'أربعة',
    'خمسة',
    'ستة',
    'سبعة',
    'ثمانية',
    'تسعة',
    'عشرة',
    'أحد عشر',
    'اثنا عشر',
    'ثلاثة عشر',
    'أربعة عشر',
    'خمسة عشر',
    'ستة عشر',
    'سبعة عشر',
    'ثمانية عشر',
    'تسعة عشر',
  ];

  static const _tens = [
    '',
    'عشرة',
    'عشرون',
    'ثلاثون',
    'أربعون',
    'خمسون',
    'ستون',
    'سبعون',
    'ثمانون',
    'تسعون',
  ];

  static const _hundreds = [
    '',
    'مائة',
    'مائتان',
    'ثلاثمائة',
    'أربعمائة',
    'خمسمائة',
    'ستمائة',
    'سبعمائة',
    'ثمانمائة',
    'تسعمائة',
  ];

  /// Formats [amount] and [currency] into Arabic words, e.g.:
  /// `فقط ... ريال يمني ... لا غير.`
  static String formatAmount(double amount, String currency) {
    final absAmount = amount.abs();
    final totalCents = (absAmount * 100).round();
    final intPart = totalCents ~/ 100;
    final fracPart = totalCents % 100;

    final currencyName = AccountNormalizer.normalizeCurrency(currency);
    final intWords = intPart == 0 ? 'صفر' : _convertInt(intPart);

    final buffer = StringBuffer('فقط $intWords $currencyName');
    if (fracPart > 0) {
      final fracWords = _convertUnder1000(fracPart);
      buffer.write(' و$fracWords جزءاً من مائة');
    }
    buffer.write(' لا غير.');
    return buffer.toString();
  }

  static String _convertInt(int n) {
    if (n == 0) return 'صفر';
    final parts = <String>[];

    final billions = n ~/ 1000000000;
    if (billions > 0) {
      parts.add(_scaleWord(billions, 'مليار', 'ملياران', 'مليارات', 'ملياراً'));
    }

    final millions = (n % 1000000000) ~/ 1000000;
    if (millions > 0) {
      parts.add(_scaleWord(millions, 'مليون', 'مليونان', 'ملايين', 'مليوناً'));
    }

    final thousands = (n % 1000000) ~/ 1000;
    if (thousands > 0) {
      parts.add(_scaleWord(thousands, 'ألف', 'ألفان', 'آلاف', 'ألفاً'));
    }

    final remainder = n % 1000;
    if (remainder > 0) {
      parts.add(_convertUnder1000(remainder));
    }

    return parts.join(' و');
  }

  static String _scaleWord(
    int count,
    String singular,
    String dual,
    String plural,
    String accusative,
  ) {
    if (count == 1) return singular;
    if (count == 2) return dual;
    final mod100 = count % 100;
    if (mod100 >= 3 && mod100 <= 10 && count < 100) {
      return '${_convertUnder1000(count)} $plural';
    }
    if (mod100 >= 11) {
      return '${_convertUnder1000(count)} $accusative';
    }
    return '${_convertUnder1000(count)} $singular';
  }

  static String _convertUnder1000(int n) {
    final parts = <String>[];
    final h = n ~/ 100;
    final rem = n % 100;
    if (h > 0) {
      parts.add(_hundreds[h]);
    }
    if (rem > 0) {
      if (rem < 20) {
        parts.add(_ones[rem]);
      } else {
        final u = rem % 10;
        final t = rem ~/ 10;
        if (u > 0) {
          parts.add('${_ones[u]} و${_tens[t]}');
        } else {
          parts.add(_tens[t]);
        }
      }
    }
    return parts.join(' و');
  }
}
