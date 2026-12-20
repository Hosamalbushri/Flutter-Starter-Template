import 'package:meta/meta.dart';

/// Immutable currency definition scoped to a company.
@immutable
class Currency {
  /// Creates a [Currency].
  const Currency({
    required this.id,
    required this.code,
    required this.name,
    required this.symbol,
    this.exchangeRate = 1.0,
    this.decimalPlaces = 2,
    this.isDefault = false,
  });

  /// Deserializes a [Currency] from a JSON map.
  factory Currency.fromJson(Map<String, Object?> json) {
    return Currency(
      id: json['id']! as String,
      code: json['code']! as String,
      name: json['name']! as String,
      symbol: json['symbol']! as String,
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      decimalPlaces: (json['decimalPlaces'] as num?)?.toInt() ?? 2,
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }

  /// Unique identifier for this currency record.
  final String id;

  /// ISO-style currency code (e.g. `SAR`, `USD`).
  final String code;

  /// Display name of the currency.
  final String name;

  /// Currency symbol (e.g. `ر.س`, `$`).
  final String symbol;

  /// Exchange rate relative to the company's base currency.
  final double exchangeRate;

  /// Number of minor decimal digits.
  final int decimalPlaces;

  /// Whether this is the default currency for the owning company.
  final bool isDefault;

  /// Returns a copy of this currency with the given fields replaced.
  Currency copyWith({
    String? id,
    String? code,
    String? name,
    String? symbol,
    double? exchangeRate,
    int? decimalPlaces,
    bool? isDefault,
  }) {
    return Currency(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      symbol: symbol ?? this.symbol,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      decimalPlaces: decimalPlaces ?? this.decimalPlaces,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  /// Serializes this [Currency] to a JSON map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'code': code,
      'name': name,
      'symbol': symbol,
      'exchangeRate': exchangeRate,
      'decimalPlaces': decimalPlaces,
      'isDefault': isDefault,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Currency &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            code == other.code &&
            name == other.name &&
            symbol == other.symbol &&
            exchangeRate == other.exchangeRate &&
            decimalPlaces == other.decimalPlaces &&
            isDefault == other.isDefault;
  }

  @override
  int get hashCode => Object.hash(
    id,
    code,
    name,
    symbol,
    exchangeRate,
    decimalPlaces,
    isDefault,
  );
}
