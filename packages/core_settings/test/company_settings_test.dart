import 'package:architecture/architecture.dart';
import 'package:config/config.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';

void main() {
  group('PrefsCompanySettingsRepository', () {
    late SharedPreferences prefs;
    late PrefsCompanySettingsRepository repository;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      repository = PrefsCompanySettingsRepository(prefs);
    });

    test('creates a company and marks it active', () async {
      final result = await repository.createCompany(
        name: 'NexaBiz Trading',
        code: 'NXB',
        initialCurrency: const Currency(
          id: '',
          code: 'sar',
          name: 'Saudi Riyal',
          symbol: 'ر.س',
        ),
      );

      expect(result, isA<Ok<Company>>());
      final company = (result as Ok<Company>).value;
      expect(company.name, 'NexaBiz Trading');
      expect(company.code, 'NXB');
      expect(company.currencies, hasLength(1));
      expect(company.defaultCurrency?.code, 'SAR');
      expect(company.defaultCurrency?.isDefault, isTrue);

      final activeResult = repository.getActiveCompany();
      expect(activeResult, isA<Ok<Company?>>());
      expect((activeResult as Ok<Company?>).value?.id, company.id);
    });

    test('rejects empty company name with ValidationFailure', () async {
      final result = await repository.createCompany(name: '   ');

      expect(result, isA<Err<Company>>());
      expect((result as Err<Company>).failure, isA<ValidationFailure>());
    });

    test(
      'adds currencies, prevents duplicates, and switches default',
      () async {
        final created =
            (await repository.createCompany(name: 'Acme Corp') as Ok<Company>)
                .value;

        final firstAdd = await repository.addCurrencyToCompany(
          companyId: created.id,
          code: 'usd',
          name: 'US Dollar',
          symbol: r'$',
        );
        expect(firstAdd, isA<Ok<Company>>());
        final withUsd = (firstAdd as Ok<Company>).value;
        expect(withUsd.currencies.single.isDefault, isTrue);

        final duplicate = await repository.addCurrencyToCompany(
          companyId: created.id,
          code: 'USD',
          name: 'Dollar',
          symbol: r'$',
        );
        expect(duplicate, isA<Err<Company>>());
        expect((duplicate as Err<Company>).failure, isA<ValidationFailure>());

        final secondAdd = await repository.addCurrencyToCompany(
          companyId: created.id,
          code: 'EUR',
          name: 'Euro',
          symbol: '€',
          exchangeRate: 0.92,
          isDefault: true,
        );
        expect(secondAdd, isA<Ok<Company>>());
        final withEur = (secondAdd as Ok<Company>).value;
        expect(withEur.currencies, hasLength(2));
        expect(withEur.defaultCurrency?.code, 'EUR');
        expect(
          withEur.currencies.firstWhere((c) => c.code == 'USD').isDefault,
          isFalse,
        );
      },
    );

    test('updates and removes currency with default fallback', () async {
      final created =
          (await repository.createCompany(name: 'Alpha Ltd') as Ok<Company>)
              .value;
      final afterUsd =
          (await repository.addCurrencyToCompany(
                    companyId: created.id,
                    code: 'USD',
                    name: 'US Dollar',
                    symbol: r'$',
                  )
                  as Ok<Company>)
              .value;
      final afterSar =
          (await repository.addCurrencyToCompany(
                    companyId: created.id,
                    code: 'SAR',
                    name: 'Saudi Riyal',
                    symbol: 'SAR',
                    exchangeRate: 3.75,
                    isDefault: true,
                  )
                  as Ok<Company>)
              .value;

      final sar = afterSar.currencies.firstWhere((c) => c.code == 'SAR');
      final updated = await repository.updateCompanyCurrency(
        companyId: created.id,
        currency: sar.copyWith(exchangeRate: 3.76),
      );
      expect(
        (updated as Ok<Company>).value.defaultCurrency?.exchangeRate,
        3.76,
      );

      final afterRemove = await repository.removeCompanyCurrency(
        companyId: created.id,
        currencyId: sar.id,
      );
      final remaining = (afterRemove as Ok<Company>).value;
      expect(remaining.currencies, hasLength(1));
      expect(remaining.defaultCurrency?.id, afterUsd.currencies.single.id);
      expect(remaining.defaultCurrency?.isDefault, isTrue);
    });

    test('persists companies across repository instances', () async {
      await repository.createCompany(name: 'Persisted Co');

      final reloadedRepo = PrefsCompanySettingsRepository(prefs);
      final listResult = reloadedRepo.listCompanies();

      expect(listResult, isA<Ok<List<Company>>>());
      expect(
        (listResult as Ok<List<Company>>).value.single.name,
        'Persisted Co',
      );
    });

    test(
      'isolates companies and active company across account scopes',
      () async {
        repository.setAccountScope('user_a');
        await repository.createCompany(name: 'Company A');

        repository.setAccountScope('user_b');
        final listB = (repository.listCompanies() as Ok<List<Company>>).value;
        final activeB = (repository.getActiveCompany() as Ok<Company?>).value;
        expect(listB, isEmpty);
        expect(activeB, isNull);

        await repository.createCompany(name: 'Company B');
        expect(
          (repository.getActiveCompany() as Ok<Company?>).value?.name,
          'Company B',
        );

        repository.setAccountScope('user_a');
        final listA = (repository.listCompanies() as Ok<List<Company>>).value;
        expect(listA.single.name, 'Company A');
        expect(
          (repository.getActiveCompany() as Ok<Company?>).value?.name,
          'Company A',
        );
      },
    );
  });

  test('CoreSettingsService builds shared data for active company', () {
    final service = CoreSettingsService(const EnvConfig());
    final now = DateTime.now().toUtc();
    final company = Company(
      id: 'comp-1',
      name: 'NexaBiz',
      code: 'NBZ',
      currencies: const <Currency>[
        Currency(
          id: 'cur-1',
          code: 'SAR',
          name: 'Saudi Riyal',
          symbol: 'ر.س',
          isDefault: true,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    final data = service.buildSharedDataForCompany(company);
    expect(data.attributes['companyId'], 'comp-1');
    expect(data.attributes['companyName'], 'NexaBiz');
    expect(data.attributes['companyCode'], 'NBZ');
    expect(data.attributes['currencyCode'], 'SAR');
    expect(data.attributes['currencySymbol'], 'ر.س');
  });
}
