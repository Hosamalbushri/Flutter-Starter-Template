import 'package:meta/meta.dart';

/// Category of an extracted counterparty or service account.
enum AccountKind {
  /// Subscriber wallet account (`تحويل مشترك`).
  subscriber,

  /// Merchant POS point (`دفع مشتريات`).
  merchantPoint,

  /// External wallet/bank account via Wenet (`تحويل من/لمحفظة/بنك`).
  externalWallet,

  /// Cash agent / exchange point (`سحب نقدي`, `إيداع نقدي`).
  cashAgent,

  /// Cash depositor when grouping cash deposits by depositor (`المودع:`).
  depositor,

  /// Remittance sender (`صرف حوالة الى المحفظة`).
  remittanceSender,

  /// Telecom/utility subscriber number (`الشحن والسداد`).
  billSubscriber,

  /// Telecom/utility service category when grouping bills by service name.
  billService,

  /// Internal FX conversion between own currency accounts (`تحويل بين حساباتي`).
  internalFx,

  /// Fallback when description cannot be matched to a known pattern.
  unclassified,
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

  /// Canonical account key used for grouping across transactions.
  String get canonicalKey {
    if (provider != null && provider!.isNotEmpty) {
      return '${kind.name}:$provider:$normalizedId';
    }
    return '${kind.name}:$normalizedId';
  }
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
