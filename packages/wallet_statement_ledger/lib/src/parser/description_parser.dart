import '../models/extracted_account.dart';
import '../models/wallet_transaction.dart';
import '../normalizer/account_normalizer.dart';

/// Options controlling how ambiguous or multi-entity operations are grouped into accounts.
class LedgerGroupingOptions {
  const LedgerGroupingOptions({
    this.groupCashDepositsByDepositor = false,
    this.groupBillsByServiceName = false,
  });

  /// When `true`, `إيداع نقدي` creates an account for the depositor (`المودع:`)
  /// instead of the exchange/agent point (`رقم النقطة`).
  final bool groupCashDepositsByDepositor;

  /// When `true`, `الشحن والسداد` groups by service name (e.g., `الانترنت`)
  /// instead of each individual subscriber/phone number.
  final bool groupBillsByServiceName;
}

/// Parses `العملية` and `البيان` of a [RawWalletTransaction] into a structured
/// [ParsedWalletTransaction] containing the counterparty [ExtractedAccountRef]
/// and [OperationMetadata].
class DescriptionParser {
  const DescriptionParser({this.options = const LedgerGroupingOptions()});

  final LedgerGroupingOptions options;

  // 1. تحويل مشترك: "من/الى حساب <NAME> - <ACCOUNT_NO>[/<NOTE>]"
  static final RegExp _sharedTransferRe = RegExp(
    r'^(?:من|الى|إلى)\s+حساب\s+(.+?)\s*-\s*(\d+)(?:\s*/\s*(.+))?$',
  );

  // 2. دفع مشتريات: "الى نقطة <MERCHANT> - <POINT_ID> /رقم العملية <OP_ID>"
  static final RegExp _merchantPaymentRe = RegExp(
    r'^(?:الى|إلى)\s+نقطة\s+(.+?)\s*-\s*(\d+)\s*/\s*رقم العملية\s+(\d+)\s*$',
  );

  // 3. تحويل من محفظة/بنك: "من المحفظة رقم (<WALLET>) - (<NAME>) من <PROVIDER> عبر <NETWORK>"
  static final RegExp _externalWalletInRe = RegExp(
    r'^من المحفظة رقم\s*\(([^)]+)\)\s*-\s*\(([^)]*)\)\s*من\s+(.+?)\s+عبر\s+(.+?)\s*$',
  );

  // 4. تحويل لمحفظة/بنك: "تحويل الى (<WALLET>) - (<NAME>) الى <PROVIDER> عبر <NETWORK>"
  static final RegExp _externalWalletOutRe = RegExp(
    r'^تحويل\s+(?:الى|إلى)\s*\(([^)]+)\)\s*-\s*\(([^)]*)\)\s*(?:الى|إلى)\s+(.+?)\s+عبر\s+(.+?)\s*$',
  );

  // 5. سحب نقدي: "الى النقطة <AGENT> رقم النقطة <POINT_ID> //كودالسحب <CODE>"
  static final RegExp _cashWithdrawalRe = RegExp(
    r'^(?:الى|إلى)\s+النقطة\s+(.+?)\s+رقم النقطة\s+(\d+)\s*//\s*كود\s*السحب\s+(\d+)\s*$',
  );

  // 6. إيداع نقدي: "من نقطة <AGENT> رقم النقطة <POINT_ID>   المودع: <DEPOSITOR>"
  static final RegExp _cashDepositRe = RegExp(
    r'^من نقطة\s+(.+?)\s+رقم النقطة\s+(\d+)\s+المودع:\s*(.+?)\s*$',
  );

  // 7. صرف حوالة الى المحفظة: "مقابل صرف حوالة من <SENDER> رقم الحوالة <REMIT_NO>"
  static final RegExp _remittanceRe = RegExp(
    r'^مقابل صرف حوالة من\s+(.+?)\s+رقم الحوالة\s+(\d+)\s*$',
  );

  // 8. الشحن والسداد: "سداد خدمة <SERVICE> للرقم <NUMBER>"
  static final RegExp _billRechargeRe = RegExp(
    r'^سداد خدمة\s+(.+?)\s+للرقم\s+(\d+)\s*$',
  );

  // 9. تحويل بين حساباتي: "مصارفة ... بسعر <RATE> ..."
  static final RegExp _fxRateRe = RegExp(r'بسعر\s+([0-9]+(?:\.[0-9]+)?)');
  static final RegExp _fxCounterRe = RegExp(
    r'([0-9,]+(?:\.[0-9]+)?)\s+(ريال\s+\S+)',
  );

  /// Parses a single [RawWalletTransaction]. Never throws on unrecognized
  /// descriptions; instead falls back to [AccountKind.unclassified].
  ParsedWalletTransaction parse(RawWalletTransaction raw) {
    final opType = parseOperationType(raw.operationRaw);
    final desc = raw.descriptionRaw.trim();

    return switch (opType) {
      OperationType.sharedTransfer => _parseSharedTransfer(raw, opType, desc),
      OperationType.merchantPayment => _parseMerchantPayment(raw, opType, desc),
      OperationType.externalWalletIn => _parseExternalWallet(
        raw,
        opType,
        desc,
        isInbound: true,
      ),
      OperationType.externalWalletOut => _parseExternalWallet(
        raw,
        opType,
        desc,
        isInbound: false,
      ),
      OperationType.cashWithdrawal => _parseCashWithdrawal(raw, opType, desc),
      OperationType.cashDeposit => _parseCashDeposit(raw, opType, desc),
      OperationType.remittancePayout => _parseRemittance(raw, opType, desc),
      OperationType.billAndRecharge => _parseBillRecharge(raw, opType, desc),
      OperationType.internalFxTransfer => _parseInternalFx(raw, opType, desc),
      OperationType.unknown => _fallback(raw, opType, desc),
    };
  }

  ParsedWalletTransaction _parseSharedTransfer(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final match = _sharedTransferRe.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final rawName = AccountNormalizer.cleanDisplayName(match.group(1)!);
    final accountId = AccountNormalizer.normalizePhoneOrAccountId(
      match.group(2)!,
    );
    final note = match.group(3)?.trim();

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.subscriber,
        normalizedId: accountId,
        rawName: rawName,
        isNameMasked: AccountNormalizer.isMaskedOrEmptyName(rawName),
      ),
      metadata: OperationMetadata(
        note: (note == null || note.isEmpty) ? null : note,
      ),
    );
  }

  ParsedWalletTransaction _parseMerchantPayment(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final match = _merchantPaymentRe.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final merchantName = AccountNormalizer.cleanDisplayName(match.group(1)!);
    final pointId = match.group(2)!.trim();
    final opId = match.group(3)!.trim();

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.merchantPoint,
        normalizedId: pointId,
        rawName: merchantName,
        isNameMasked: AccountNormalizer.isMaskedOrEmptyName(merchantName),
      ),
      metadata: OperationMetadata(externalOperationId: opId),
    );
  }

  ParsedWalletTransaction _parseExternalWallet(
    RawWalletTransaction raw,
    OperationType opType,
    String desc, {
    required bool isInbound,
  }) {
    final re = isInbound ? _externalWalletInRe : _externalWalletOutRe;
    final match = re.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final walletId = AccountNormalizer.normalizePhoneOrAccountId(
      match.group(1)!,
    );
    final rawName = AccountNormalizer.cleanDisplayName(match.group(2)!);
    final provider = AccountNormalizer.cleanDisplayName(match.group(3)!);
    final network = AccountNormalizer.cleanDisplayName(match.group(4)!);

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.externalWallet,
        normalizedId: walletId,
        rawName: rawName,
        provider: provider,
        isNameMasked: AccountNormalizer.isMaskedOrEmptyName(rawName),
      ),
      metadata: OperationMetadata(providerName: provider, networkName: network),
    );
  }

  ParsedWalletTransaction _parseCashWithdrawal(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final match = _cashWithdrawalRe.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final agentName = AccountNormalizer.cleanDisplayName(match.group(1)!);
    final pointId = match.group(2)!.trim();
    final code = match.group(3)!.trim();

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.cashAgent,
        normalizedId: pointId,
        rawName: agentName,
        isNameMasked: AccountNormalizer.isMaskedOrEmptyName(agentName),
      ),
      metadata: OperationMetadata(withdrawalCode: code),
    );
  }

  ParsedWalletTransaction _parseCashDeposit(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final match = _cashDepositRe.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final agentName = AccountNormalizer.cleanDisplayName(match.group(1)!);
    final pointId = match.group(2)!.trim();
    final depositor = AccountNormalizer.cleanDisplayName(match.group(3)!);

    final accountRef = options.groupCashDepositsByDepositor
        ? ExtractedAccountRef(
            kind: AccountKind.depositor,
            normalizedId: AccountNormalizer.normalizeArabicText(depositor),
            rawName: depositor,
            isNameMasked: AccountNormalizer.isMaskedOrEmptyName(depositor),
          )
        : ExtractedAccountRef(
            kind: AccountKind.cashAgent,
            normalizedId: pointId,
            rawName: agentName,
            isNameMasked: AccountNormalizer.isMaskedOrEmptyName(agentName),
          );

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: accountRef,
      metadata: OperationMetadata(
        depositorName: depositor,
        note: options.groupCashDepositsByDepositor
            ? 'عبر $agentName ($pointId)'
            : 'المودع: $depositor',
      ),
    );
  }

  ParsedWalletTransaction _parseRemittance(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final match = _remittanceRe.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final senderName = AccountNormalizer.cleanDisplayName(match.group(1)!);
    final remitNo = match.group(2)!.trim();

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.remittanceSender,
        normalizedId: AccountNormalizer.normalizeArabicText(senderName),
        rawName: senderName,
        isNameMasked: AccountNormalizer.isMaskedOrEmptyName(senderName),
      ),
      metadata: OperationMetadata(remittanceNumber: remitNo),
    );
  }

  ParsedWalletTransaction _parseBillRecharge(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final match = _billRechargeRe.firstMatch(desc);
    if (match == null) return _fallback(raw, opType, desc);

    final serviceName = AccountNormalizer.cleanDisplayName(match.group(1)!);
    final subscriberNo = match.group(2)!.trim();

    final accountRef = options.groupBillsByServiceName
        ? ExtractedAccountRef(
            kind: AccountKind.billService,
            normalizedId: AccountNormalizer.normalizeArabicText(serviceName),
            rawName: serviceName,
          )
        : ExtractedAccountRef(
            kind: AccountKind.billSubscriber,
            normalizedId: subscriberNo,
            rawName: '$serviceName ($subscriberNo)',
          );

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: accountRef,
      metadata: OperationMetadata(
        serviceName: serviceName,
        note: options.groupBillsByServiceName
            ? 'للرقم $subscriberNo'
            : serviceName,
      ),
    );
  }

  ParsedWalletTransaction _parseInternalFx(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final rateMatch = _fxRateRe.firstMatch(desc);
    final counterMatch = _fxCounterRe.firstMatch(desc);

    final rate = rateMatch != null
        ? double.tryParse(rateMatch.group(1)!)
        : null;
    final counterAmount = counterMatch != null
        ? double.tryParse(counterMatch.group(1)!.replaceAll(',', ''))
        : null;
    final counterCurrency = counterMatch?.group(2)?.trim();

    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.internalFx,
        normalizedId: counterCurrency ?? 'FX',
        rawName: 'تحويل بين حساباتي (${counterCurrency ?? raw.currency})',
      ),
      metadata: OperationMetadata(
        exchangeRate: rate,
        counterAmount: counterAmount,
        counterCurrency: counterCurrency,
      ),
    );
  }

  ParsedWalletTransaction _fallback(
    RawWalletTransaction raw,
    OperationType opType,
    String desc,
  ) {
    final normalized = AccountNormalizer.normalizeArabicText(desc);
    return ParsedWalletTransaction(
      raw: raw,
      operationType: opType,
      accountRef: ExtractedAccountRef(
        kind: AccountKind.unclassified,
        normalizedId: normalized.isEmpty ? raw.referenceNumber : normalized,
        rawName: desc.isEmpty ? raw.operationRaw : desc,
      ),
    );
  }
}
