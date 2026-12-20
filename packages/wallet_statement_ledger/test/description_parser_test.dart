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

  group('DescriptionParser (unified point / subscriber / other)', () {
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
      expect(parsed.accountRef.canonicalKey, 'subscriber:775670062');
      expect(parsed.accountRef.rawName, 'احمد نصر احمد الظاهري');
      expect(parsed.accountRef.isNameMasked, isFalse);
      expect(parsed.metadata.note, 'على المركز');
    });

    test('detects masked name in تحويل مشترك without losing phone number', () {
      final parsed = parser.parse(
        _tx(
          debit: 3000,
          operation: 'تحويل مشترك',
          description: 'الى حساب ش*** ع*** م*** ن*** ا***** - 775597901',
        ),
      );

      expect(parsed.accountRef.kind, AccountKind.subscriber);
      expect(parsed.accountRef.canonicalKey, 'subscriber:775597901');
      expect(parsed.accountRef.isNameMasked, isTrue);
    });

    test('parses دفع مشتريات as AccountKind.point keyed by point number', () {
      final parsed = parser.parse(
        _tx(
          debit: 1000,
          operation: 'دفع مشتريات',
          description:
              'الى نقطة النهاري للفواكة(رشيد حسن طاهر)-مذبح - 545911 /رقم العملية 411525025294',
        ),
      );

      expect(parsed.operationType, OperationType.merchantPayment);
      expect(parsed.accountRef.kind, AccountKind.point);
      expect(parsed.accountRef.canonicalKey, 'point:545911');
      expect(parsed.accountRef.rawName, 'النهاري للفواكة(رشيد حسن طاهر)-مذبح');
      expect(parsed.metadata.externalOperationId, '411525025294');
    });

    test(
      'unifies تحويل من محفظة/بنك and الشحن والسداد to subscriber:<phone>',
      () {
        final wenet = parser.parse(
          _tx(
            credit: 400,
            operation: 'تحويل من محفظة/بنك',
            description:
                'من المحفظة رقم (967773939279) - (حسام حازم علي مصلح البشاري) من ون كاش عبر Wenet',
          ),
        );
        final bill = parser.parse(
          _tx(
            debit: 300,
            operation: 'الشحن والسداد',
            description: 'سداد خدمة يمن موبايل للرقم 773939279',
          ),
        );

        expect(wenet.accountRef.kind, AccountKind.subscriber);
        expect(wenet.accountRef.canonicalKey, 'subscriber:773939279');
        expect(bill.accountRef.kind, AccountKind.subscriber);
        expect(bill.accountRef.canonicalKey, 'subscriber:773939279');
      },
    );

    test('parses تحويل لمحفظة/بنك with masked XXXX name as subscriber', () {
      final parsed = parser.parse(
        _tx(
          debit: 5100,
          operation: 'تحويل لمحفظة/بنك',
          description:
              'تحويل الى (784040308) - (XXXX XXXXXXX ) الى موبايل موني عبر Wenet',
        ),
      );

      expect(parsed.operationType, OperationType.externalWalletOut);
      expect(parsed.accountRef.kind, AccountKind.subscriber);
      expect(parsed.accountRef.canonicalKey, 'subscriber:784040308');
      expect(parsed.accountRef.isNameMasked, isTrue);
    });

    test('unifies سحب نقدي and إيداع نقدي under point:<pointNumber>', () {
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

      expect(withdrawal.accountRef.kind, AccountKind.point);
      expect(withdrawal.accountRef.canonicalKey, 'point:550305');
      expect(deposit.accountRef.kind, AccountKind.point);
      expect(deposit.accountRef.canonicalKey, 'point:550305');
      expect(deposit.metadata.depositorName, 'خولة عبدالله صالح البشاري');
    });

    test('parses صرف حوالة الى المحفظة as AccountKind.other', () {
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
      expect(parsed.accountRef.kind, AccountKind.other);
      expect(parsed.accountRef.rawName, 'فضل حسين محمد الحداء');
      expect(parsed.metadata.remittanceNumber, '5535126275');
    });

    test('parses تحويل بين حساباتي FX conversion as AccountKind.other', () {
      final parsed = parser.parse(
        _tx(
          credit: 69750,
          operation: 'تحويل بين حساباتي',
          description: 'مصارفة 500 ريال سعودي  بسعر 139.5',
        ),
      );

      expect(parsed.operationType, OperationType.internalFxTransfer);
      expect(parsed.accountRef.kind, AccountKind.other);
      expect(parsed.metadata.exchangeRate, 139.5);
      expect(parsed.metadata.counterAmount, 500);
      expect(parsed.metadata.counterCurrency, 'ريال سعودي');
    });

    test(
      'parses دفع مشتريات without dash before pointId and with /Offline suffix',
      () {
        final mshwly = parser.parse(
          _tx(
            debit: 20000,
            operation: 'دفع مشتريات',
            description:
                'الى نقطة المشولي للملابس الرياضية -هائل  511704 /رقم العملية 4337124183386    ',
          ),
        );
        expect(mshwly.accountRef.kind, AccountKind.point);
        expect(mshwly.accountRef.normalizedId, '511704');
        expect(mshwly.accountRef.rawName, 'المشولي للملابس الرياضية -هائل');
        expect(mshwly.metadata.externalOperationId, '4337124183386');

        final zubairi = parser.parse(
          _tx(
            debit: 4000,
            operation: 'دفع مشتريات',
            description:
                'الى نقطة عبدالله الزبيري لبيع القات -شملان - 540343 /رقم العملية 3351133610495/Offline',
          ),
        );
        expect(zubairi.accountRef.kind, AccountKind.point);
        expect(zubairi.accountRef.normalizedId, '540343');
        expect(zubairi.accountRef.rawName, 'عبدالله الزبيري لبيع القات -شملان');
        expect(zubairi.metadata.externalOperationId, '3351133610495');
        expect(zubairi.metadata.note, 'Offline');

        final recharge = parser.parse(
          _tx(
            debit: 1600,
            operation: 'الشحن والسداد',
            description:
                'سداد خدمة يمن موبايل باقات - دفع مسبق (باقة مزايا تواصل) للرقم 773939279//مبلغ السلفة 100 ريال',
          ),
        );
        expect(recharge.accountRef.kind, AccountKind.subscriber);
        expect(recharge.accountRef.normalizedId, '773939279');
      },
    );
  });
}
