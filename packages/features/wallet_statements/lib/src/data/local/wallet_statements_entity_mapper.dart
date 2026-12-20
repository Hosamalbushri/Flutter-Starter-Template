import 'dart:convert';

import 'package:database/database.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

/// Maps between `wallet_statement_ledger` domain models and ObjectBox entities.
class WalletStatementsEntityMapper {
  const WalletStatementsEntityMapper._();

  static AccountKind mapStoredKind(String kindName) => switch (kindName) {
    'point' || 'merchantPoint' || 'cashAgent' => AccountKind.point,
    'subscriber' ||
    'externalWallet' ||
    'billSubscriber' => AccountKind.subscriber,
    _ => AccountKind.other,
  };

  static AccountIdentity accountFromEntity(WalletAccountEntity entity) {
    final kind = mapStoredKind(entity.kindName);
    final observed = (jsonDecode(entity.observedNamesJson) as List<dynamic>)
        .map((e) => e.toString())
        .toList();

    return AccountIdentity(
      key: entity.accountKey,
      kind: kind,
      normalizedId: entity.normalizedId,
      displayName: entity.displayName,
      provider: entity.provider,
      observedNames: List.unmodifiable(observed),
    );
  }

  static WalletAccountEntity accountToEntity(
    AccountIdentity account, {
    int existingId = 0,
    int transactionCount = 0,
    double totalVolume = 0,
    DateTime? lastTransactionAt,
    DateTime? updatedAt,
  }) => WalletAccountEntity(
    id: existingId,
    accountKey: account.key,
    kindName: account.kind.name,
    normalizedId: account.normalizedId,
    displayName: account.displayName,
    displayNameNormalized: AccountNormalizer.normalizeArabicText(
      account.displayName,
    ),
    provider: account.provider,
    observedNamesJson: jsonEncode(account.observedNames),
    transactionCount: transactionCount,
    totalVolume: totalVolume,
    lastTransactionAt: (lastTransactionAt ?? DateTime.now()).toUtc(),
    updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
  );

  static ParsedWalletTransaction transactionFromEntity(
    WalletTransactionEntity entity,
    AccountIdentity account,
  ) {
    final opType =
        entity.operationTypeCode >= 0 &&
            entity.operationTypeCode < OperationType.values.length
        ? OperationType.values[entity.operationTypeCode]
        : OperationType.unknown;

    return ParsedWalletTransaction(
      raw: RawWalletTransaction(
        debit: entity.debit,
        credit: entity.credit,
        currency: entity.currency,
        timestamp: entity.timestamp.toLocal(),
        operationRaw: entity.operationRaw,
        walletBalanceAfter: entity.walletBalanceAfter,
        referenceNumber: entity.referenceNumber,
        descriptionRaw: entity.descriptionRaw,
      ),
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: account.kind,
        normalizedId: account.normalizedId,
        rawName: account.displayName,
        provider: account.provider,
      ),
      metadata: OperationMetadata(
        note: entity.note,
        externalOperationId: entity.externalOperationId,
        withdrawalCode: entity.withdrawalCode,
        remittanceNumber: entity.remittanceNumber,
        depositorName: entity.depositorName,
        serviceName: entity.serviceName,
        providerName: entity.providerName,
        networkName: entity.networkName,
        exchangeRate: entity.exchangeRate,
        counterAmount: entity.counterAmount,
        counterCurrency: entity.counterCurrency,
      ),
    );
  }

  static WalletTransactionEntity transactionToEntity(
    ParsedWalletTransaction tx,
  ) => WalletTransactionEntity(
    deduplicationKey: tx.raw.deduplicationKey,
    accountKey: tx.accountRef.canonicalKey,
    currency: tx.raw.currency,
    timestamp: tx.raw.timestamp.toUtc(),
    debit: tx.raw.debit,
    credit: tx.raw.credit,
    walletBalanceAfter: tx.raw.walletBalanceAfter,
    operationRaw: tx.raw.operationRaw,
    operationTypeCode: tx.operationType.index,
    referenceNumber: tx.raw.referenceNumber,
    descriptionRaw: tx.raw.descriptionRaw,
    note: tx.metadata.note,
    externalOperationId: tx.metadata.externalOperationId,
    withdrawalCode: tx.metadata.withdrawalCode,
    remittanceNumber: tx.metadata.remittanceNumber,
    depositorName: tx.metadata.depositorName,
    serviceName: tx.metadata.serviceName,
    providerName: tx.metadata.providerName,
    networkName: tx.metadata.networkName,
    exchangeRate: tx.metadata.exchangeRate,
    counterAmount: tx.metadata.counterAmount,
    counterCurrency: tx.metadata.counterCurrency,
  );
}
