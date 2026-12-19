import 'package:objectbox/objectbox.dart';

/// ObjectBox row for a persisted wallet statement transaction.
@Entity()
class WalletTransactionEntity {
  WalletTransactionEntity({
    this.id = 0,
    required this.deduplicationKey,
    required this.accountKey,
    required this.currency,
    required this.timestamp,
    required this.debit,
    required this.credit,
    required this.walletBalanceAfter,
    required this.operationRaw,
    required this.operationTypeCode,
    required this.referenceNumber,
    required this.descriptionRaw,
    this.note,
    this.externalOperationId,
    this.withdrawalCode,
    this.remittanceNumber,
    this.depositorName,
    this.serviceName,
    this.providerName,
    this.networkName,
    this.exchangeRate,
    this.counterAmount,
    this.counterCurrency,
  });

  @Id()
  int id;

  /// Composite unique key `${referenceNumber}::${currency}` to prevent
  /// duplicate imports across overlapping statement exports.
  @Unique()
  String deduplicationKey;

  @Index()
  String accountKey;

  @Index()
  String currency;

  @Property(type: PropertyType.dateNanoUtc)
  @Index()
  DateTime timestamp;

  double debit;
  double credit;
  double walletBalanceAfter;

  String operationRaw;
  int operationTypeCode;
  String referenceNumber;
  String descriptionRaw;

  String? note;
  String? externalOperationId;
  String? withdrawalCode;
  String? remittanceNumber;
  String? depositorName;
  String? serviceName;
  String? providerName;
  String? networkName;
  double? exchangeRate;
  double? counterAmount;
  String? counterCurrency;
}
