import 'package:meta/meta.dart';

import 'currency.dart';

/// Immutable company entity holding its configured [currencies].
@immutable
class Company {
  /// Creates a [Company].
  const Company({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.code,
    this.currencies = const <Currency>[],
  });

  /// Deserializes a [Company] from a JSON map.
  factory Company.fromJson(Map<String, Object?> json) {
    final rawCurrencies = json['currencies'] as List<Object?>? ?? const [];
    return Company(
      id: json['id']! as String,
      name: json['name']! as String,
      code: json['code'] as String?,
      currencies: rawCurrencies
          .whereType<Map<String, Object?>>()
          .map(Currency.fromJson)
          .toList(growable: false),
      createdAt: DateTime.parse(json['createdAt']! as String),
      updatedAt: DateTime.parse(json['updatedAt']! as String),
    );
  }

  /// Unique identifier for this company.
  final String id;

  /// Company display name.
  final String name;

  /// Optional short company code.
  final String? code;

  /// Currencies configured for this company.
  final List<Currency> currencies;

  /// Creation timestamp (UTC).
  final DateTime createdAt;

  /// Last update timestamp (UTC).
  final DateTime updatedAt;

  /// Returns the default currency for this company, or the first currency if
  /// none is explicitly marked default, or `null` when [currencies] is empty.
  Currency? get defaultCurrency {
    for (final currency in currencies) {
      if (currency.isDefault) return currency;
    }
    return currencies.isEmpty ? null : currencies.first;
  }

  /// Returns a copy of this company with the given fields replaced.
  Company copyWith({
    String? id,
    String? name,
    String? code,
    List<Currency>? currencies,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Company(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      currencies: currencies ?? this.currencies,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Serializes this [Company] to a JSON map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'code': code,
      'currencies': currencies
          .map((currency) => currency.toJson())
          .toList(growable: false),
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Company || runtimeType != other.runtimeType) return false;
    if (id != other.id ||
        name != other.name ||
        code != other.code ||
        createdAt != other.createdAt ||
        updatedAt != other.updatedAt ||
        currencies.length != other.currencies.length) {
      return false;
    }
    for (var i = 0; i < currencies.length; i++) {
      if (currencies[i] != other.currencies[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    code,
    Object.hashAll(currencies),
    createdAt,
    updatedAt,
  );
}
