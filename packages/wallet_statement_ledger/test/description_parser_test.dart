import 'package:test/test.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

RawWalletTransaction _tx({
  double debit = 0,
  double credit = 0,
  String currency = 'ريال يمني',
  String operation = 'تحويل مشترك',
  String description = '',
  String ref = '100001',
}) => RawWalletTransaction(
  debit: debit,
  credit: credit,
  currency: currency,
  timestamp: DateTime(2026, 5, 1, 12, 0),
  operationRaw: operation,
  walletBalanceAfter: 0,
  referenceNumber: ref,
  descriptionRaw: description,
);

void main() {
  const parser = DescriptionParser();

  group('DescriptionParser', () {
    test('parses تحويل مشترك credit with optional trailing note', () {
      final parsed = parser.parse(
        _tx(
          credit: 5000,
          operation: 'تحويل مشترك',
          description: 'من حساب احمد نصر احمد الظاهري - 775670062/على المركز ',
        ),
      );

      expect(parsed.operationType, OperationType.sharedTransfer);
      expect(parsed.accountRef.kind, AccountKind.subscriber);
      expect(parsed.accountRef.normalizedId, '775670062');
      expect(parsed.accountRef.rawName, 'احمد نصر احمد الظاهري');
      expect(parsed.accountRef.isNameMasked, isFalse);
      expect(parsed.metadata.note, 'على المركز');
    });

    test('detects masked name in تحويل مشترك without losing accountId', () {
      final parsed = parser.parse(
        _tx(
          debit: 3000,
          operation: 'تحويل مشترك',
          description: 'الى حساب ش*** ع*** م*** ن*** ا***** - 775597901',
        ),
      );

      expect(parsed.accountRef.kind, AccountKind.subscriber);
      expect(parsed.accountRef.normalizedId, '775597901');
      expect(parsed.accountRef.isNameMasked, isTrue);
    });

    test('parses دفع مشتريات with hyphens and parentheses in merchant name', () {
      final parsed = parser.parse(
        _tx(
          debit: 1000,
          operation: 'دفع مشتريات',
          description:
              'الى نقطة النهاري للفواكة(رشيد حسن طاهر)-مذبح - 545911 /رقم العملية 411525025294',
        ),
      );

      expect(parsed.operationType, OperationType.merchantPayment);
      expect(parsed.accountRef.kind, AccountKind.merchantPoint);
      expect(parsed.accountRef.normalizedId, '545911');
      expect(parsed.accountRef.rawName, 'النهاري للفواكة(رشيد حسن طاهر)-مذبح');
      expect(parsed.metadata.externalOperationId, '411525025294');
    });

    test('parses تحويل من محفظة/بنك and normalizes 967 country prefix', () {
      final parsed = parser.parse(
        _tx(
          credit: 400,
          operation: 'تحويل من محفظة/بنك',
          description:
              'من المحفظة رقم (967773939279) - (حسام حازم علي مصلح البشاري) من ون كاش عبر Wenet',
        ),
      );

      expect(parsed.operationType, OperationType.externalWalletIn);
      expect(parsed.accountRef.kind, AccountKind.externalWallet);
      expect(parsed.accountRef.normalizedId, '773939279');
      expect(parsed.accountRef.provider, 'ون كاش');
      expect(parsed.metadata.networkName, 'Wenet');
    });

    test('parses تحويل لمحفظة/بنك with masked XXXX name', () {
      final parsed = parser.parse(
        _tx(
          debit: 5100,
          operation: 'تحويل لمحفظة/بنك',
          description:
              'تحويل الى (784040308) - (XXXX XXXXXXX ) الى موبايل موني عبر Wenet',
        ),
      );

      expect(parsed.operationType, OperationType.externalWalletOut);
      expect(parsed.accountRef.kind, AccountKind.externalWallet);
      expect(parsed.accountRef.normalizedId, '784040308');
      expect(parsed.accountRef.provider, 'موبايل موني');
      expect(parsed.accountRef.isNameMasked, isTrue);
    });

    test('parses سحب نقدي and إيداع نقدي linking same cash agent', () {
      final withdrawal = parser.parse(
        _tx(
          debit: 7050,
          operation: 'سحب نقدي',
          description:
              'الى النقطة الصقر موني للصرافة رقم النقطة 550305 //كودالسحب 148676',
        ),
      );
      final deposit = parser.parse(
        _tx(
          credit: 41900,
          operation: 'إيداع نقدي',
          description:
              'من نقطة الصقر موني للصرافة رقم النقطة 550305   المودع: خولة عبدالله صالح البشاري',
        ),
      );

      expect(withdrawal.accountRef.canonicalKey, 'cashAgent:550305');
      expect(withdrawal.metadata.withdrawalCode, '148676');
      expect(deposit.accountRef.canonicalKey, 'cashAgent:550305');
      expect(deposit.metadata.depositorName, 'خولة عبدالله صالح البشاري');
    });

    test('supports grouping إيداع نقدي by depositor when configured', () {
      const depositorParser = DescriptionParser(
        options: LedgerGroupingOptions(groupCashDepositsByDepositor: true),
      );
      final deposit = depositorParser.parse(
        _tx(
          credit: 41900,
          operation: 'إيداع نقدي',
          description:
              'من نقطة الصقر موني للصرافة رقم النقطة 550305   المودع: خولة عبدالله صالح البشاري',
        ),
      );

      expect(deposit.accountRef.kind, AccountKind.depositor);
      expect(deposit.accountRef.rawName, 'خولة عبدالله صالح البشاري');
    });

    test('parses صرف حوالة الى المحفظة', () {
      final parsed = parser.parse(
        _tx(
          credit: 500,
          currency: 'ريال سعودي',
          operation: 'صرف حوالة الى المحفظة',
          description:
              'مقابل صرف حوالة من فضل حسين محمد الحداء رقم الحوالة 5535126275',
        ),
      );

      expect(parsed.operationType, OperationType.remittancePayout);
      expect(parsed.accountRef.kind, AccountKind.remittanceSender);
      expect(parsed.accountRef.rawName, 'فضل حسين محمد الحداء');
      expect(parsed.metadata.remittanceNumber, '5535126275');
    });

    test('parses الشحن والسداد', () {
      final parsed = parser.parse(
        _tx(
          debit: 500,
          operation: 'الشحن والسداد',
          description: 'سداد خدمة الانترنت للرقم 01384441',
        ),
      );

      expect(parsed.operationType, OperationType.billAndRecharge);
      expect(parsed.accountRef.kind, AccountKind.billSubscriber);
      expect(parsed.accountRef.normalizedId, '01384441');
      expect(parsed.metadata.serviceName, 'الانترنت');
    });

    test('parses تحويل بين حساباتي FX conversion', () {
      final parsed = parser.parse(
        _tx(
          credit: 69750,
          operation: 'تحويل بين حساباتي',
          description: 'مصارفة 500 ريال سعودي  بسعر 139.5',
        ),
      );

      expect(parsed.operationType, OperationType.internalFxTransfer);
      expect(parsed.accountRef.kind, AccountKind.internalFx);
      expect(parsed.metadata.exchangeRate, 139.5);
      expect(parsed.metadata.counterAmount, 500);
      expect(parsed.metadata.counterCurrency, 'ريال سعودي');
    });
  });
}
