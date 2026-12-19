import 'package:meta/meta.dart';

/// Unified category of an extracted wallet account.
///
/// Wallet counterparties are fundamentally either:
/// - [point]: A merchant or cash agent point identified by its `pointNumber`.
/// - [subscriber]: A wallet/phone subscriber identified by its normalized `phoneNumber`.
/// - [other]: Operations without a point or phone number (remittance payouts,
///   internal FX conversions, or unclassified descriptions).
enum AccountKind {
  /// Merchant POS or cash agent point (`دفع مشتريات`, `سحب نقدي`, `إيداع نقدي`).
  point,

  /// Subscriber / phone account (`تحويل مشترك`, `تحويل من/لمحفظة/بنك`, `الشحن والسداد`).
  subscriber,

  /// Remittance senders, internal FX, or unclassified entries.
  other,
}

/// Per-transaction extracted reference before cross-transaction name resolution.
@immutable
class ExtractedAccountRef {
  const ExtractedAccountRef({
    required this.kind,
    required this.normalizedId,
    this.rawName,
    this.provider,
    this.isNameMasked = false,
  });

  final AccountKind kind;
  final String normalizedId;
  final String? rawName;
  final String? provider;
  final bool isNameMasked;

  /// Canonical account key used for lookup and grouping across all operations.
  ///
  /// For [AccountKind.point]: `point:<pointNumber>`.
  /// For [AccountKind.subscriber]: `subscriber:<normalizedPhone>`.
  /// For [AccountKind.other]: `other:<normalizedId>`.
  String get canonicalKey => '${kind.name}:$normalizedId';
}

/// Resolved counterparty account identity aggregated across all transactions.
@immutable
class AccountIdentity {
  const AccountIdentity({
    required this.key,
    required this.kind,
    required this.normalizedId,
    required this.displayName,
    this.provider,
    this.observedNames = const [],
  });

  final String key;
  final AccountKind kind;
  final String normalizedId;

  /// Best non-masked human-readable name observed, or [normalizedId] if none.
  final String displayName;
  final String? provider;

  /// All distinct raw names seen for this account (useful for audit/aliases).
  final List<String> observedNames;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountIdentity &&
          runtimeType == other.runtimeType &&
          key == other.key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'AccountIdentity($key, "$displayName")';
}
