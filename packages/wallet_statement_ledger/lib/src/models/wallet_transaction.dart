import 'package:meta/meta.dart';

import 'extracted_account.dart';

/// Known operation categories in mobile wallet statement exports.
enum OperationType {
  /// Peer-to-peer transfer between subscribers (`تحويل مشترك`).
  sharedTransfer,

  /// POS / merchant purchase payment (`دفع مشتريات`).
  merchantPayment,

  /// Inbound transfer from an external wallet/bank (`تحويل من محفظة/بنك`).
  externalWalletIn,

  /// Outbound transfer to an external wallet/bank (`تحويل لمحفظة/بنك`).
  externalWalletOut,

  /// Cash withdrawal at an exchange/agent point (`سحب نقدي`).
  cashWithdrawal,

  /// Cash deposit at an exchange/agent point (`إيداع نقدي`).
  cashDeposit,

  /// Remittance payout into wallet (`صرف حوالة الى المحفظة`).
  remittancePayout,

  /// Telecom recharge and bill payment (`الشحن والسداد`).
  billAndRecharge,

  /// Internal FX conversion between own currency sub-accounts (`تحويل بين حساباتي`).
  internalFxTransfer,

  /// Unrecognized operation type fallback.
  unknown,
}

/// Maps raw Arabic operation names from the `العملية` column to [OperationType].
OperationType parseOperationType(String raw) {
  final normalized = raw.trim();
  return switch (normalized) {
    'تحويل مشترك' => OperationType.sharedTransfer,
    'دفع مشتريات' => OperationType.merchantPayment,
    'تحويل من محفظة/بنك' => OperationType.externalWalletIn,
    'تحويل لمحفظة/بنك' => OperationType.externalWalletOut,
    'سحب نقدي' => OperationType.cashWithdrawal,
    'إيداع نقدي' || 'ايداع نقدي' => OperationType.cashDeposit,
    'صرف حوالة الى المحفظة' ||
    'صرف حوالة إلى المحفظة' =>
      OperationType.remittancePayout,
    'الشحن والسداد' => OperationType.billAndRecharge,
    'تحويل بين حساباتي' => OperationType.internalFxTransfer,
    _ => OperationType.unknown,
  };
}

/// Raw transaction row as read from the statement table before counterparty parsing.
@immutable
class RawWalletTransaction {
  const RawWalletTransaction({
    required this.debit,
    required this.credit,
    required this.currency,
    required this.timestamp,
    required this.operationRaw,
    required this.walletBalanceAfter,
    required this.referenceNumber,
    required this.descriptionRaw,
    this.sourceRowNumber,
  });

  /// Amount debited from the wallet (`مدين`).
  final double debit;

  /// Amount credited to the wallet (`دائن`).
  final double credit;

  /// Currency label (e.g., `ريال يمني`, `ريال سعودي`).
  final String currency;

  /// Transaction timestamp parsed from `DD/MM/YYYY (HH:mm)`.
  final DateTime timestamp;

  /// Raw text from the `العملية` column.
  final String operationRaw;

  /// Wallet running balance after this transaction (`الرصيد`).
  final double walletBalanceAfter;

  /// Reference number (`الرقم المرجعي`).
  final String referenceNumber;

  /// Raw narrative text from the `البيان` column.
  final String descriptionRaw;

  /// 1-based source row index in the Excel sheet, if available.
  final int? sourceRowNumber;

  /// Composite deduplication key: `(referenceNumber, currency)`.
  ///
  /// Required because FX conversions (`تحويل بين حساباتي`) share the same
  /// reference number across two different currency rows.
  String get deduplicationKey => '${referenceNumber.trim()}::${currency.trim()}';

  /// Net effect on the wallet (`credit - debit`).
  double get walletNetDelta => credit - debit;
}

/// Extra structured metadata extracted from `البيان`.
@immutable
class OperationMetadata {
  const OperationMetadata({
    this.note,
    this.externalOperationId,
    this.withdrawalCode,
    this.remittanceNumber,
    this.depositorName,
    this.serviceName,
    this.networkName,
    this.providerName,
    this.exchangeRate,
    this.counterAmount,
    this.counterCurrency,
  });

  /// Optional trailing note after `/` (e.g., `على المركز`, `المحاسب`).
  final String? note;

  /// POS operation number (`رقم العملية`).
  final String? externalOperationId;

  /// Cash withdrawal code (`كودالسحب`).
  final String? withdrawalCode;

  /// Remittance reference number (`رقم الحوالة`).
  final String? remittanceNumber;

  /// Depositor name for cash deposits (`المودع:`).
  final String? depositorName;

  /// Telecom/utility service name for `الشحن والسداد`.
  final String? serviceName;

  /// Inter-wallet network name (e.g., `Wenet`).
  final String? networkName;

  /// External wallet/bank provider (e.g., `موبايل موني`, `ون كاش`, `جوالي`, `فلوسك`).
  final String? providerName;

  /// Exchange rate for `تحويل بين حساباتي`.
  final double? exchangeRate;

  /// Counter-currency amount for `تحويل بين حساباتي`.
  final double? counterAmount;

  /// Counter-currency name for `تحويل بين حساباتي`.
  final String? counterCurrency;
}

/// Parsed transaction enriched with operation type, counterparty account reference, and metadata.
@immutable
class ParsedWalletTransaction {
  const ParsedWalletTransaction({
    required this.raw,
    required this.operationType,
    required this.accountRef,
    this.metadata = const OperationMetadata(),
  });

  final RawWalletTransaction raw;
  final OperationType operationType;
  final ExtractedAccountRef accountRef;
  final OperationMetadata metadata;
}
