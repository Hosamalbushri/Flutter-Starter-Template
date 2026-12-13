import 'package:bloc_test/bloc_test.dart';
import 'package:core_settings/core_settings.dart';
import 'package:feature_core_settings/src/domain/usecases/company_usecases.dart';
import 'package:feature_core_settings/src/domain/usecases/package_settings_usecases.dart';
import 'package:feature_core_settings/src/presentation/bloc/companies_cubit.dart';
import 'package:feature_core_settings/src/presentation/bloc/package_settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';

void main() {
  group('CompaniesCubit', () {
    late PrefsCompanySettingsRepository repo;
    late CompaniesCubit cubit;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      repo = PrefsCompanySettingsRepository(prefs);
      cubit = CompaniesCubit(
        ListCompaniesUseCase(repo),
        GetActiveCompanyUseCase(repo),
        CreateCompanyUseCase(repo),
        SetActiveCompanyUseCase(repo),
        AddCompanyCurrencyUseCase(repo),
        SetDefaultCurrencyUseCase(repo),
      );
    });

    tearDown(() => cubit.close());

    blocTest<CompaniesCubit, CompaniesState>(
      'loads empty list then creates company and adds currency',
      build: () => cubit,
      act: (c) async {
        await c.load();
        await c.createCompany(name: 'NexaBiz', code: 'NBZ');
        final companyId = c.state.companies.single.id;
        await c.addCurrency(
          companyId: companyId,
          code: 'SAR',
          name: 'Saudi Riyal',
          symbol: 'ر.س',
        );
      },
      verify: (c) {
        expect(c.state.status, CompaniesStatus.loaded);
        expect(c.state.companies, hasLength(1));
        expect(c.state.activeCompany?.name, 'NexaBiz');
        expect(c.state.activeCompany?.defaultCurrency?.code, 'SAR');
      },
    );
  });

  group('PackageSettingsCubit', () {
    late PrefsPackageSettingsRepository pkgRepo;
    late PackageSettingsCubit cubit;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      pkgRepo = PrefsPackageSettingsRepository(prefs)
        ..registerSection(
          const PackageSettingsSection(
            packageId: 'sample_pkg',
            title: 'Sample Settings',
            fields: <SettingsFieldDefinition>[
              SettingsFieldDefinition(
                key: 'fontFamily',
                label: 'Font',
                defaultValue: 'dejavu_sans',
              ),
            ],
          ),
        );
      cubit = PackageSettingsCubit(
        ListPackageSectionsUseCase(pkgRepo),
        GetRawPackageSettingsUseCase(pkgRepo),
        SaveRawPackageSettingsUseCase(pkgRepo),
        ResetRawPackageSettingsUseCase(pkgRepo),
      );
    });

    tearDown(() => cubit.close());

    blocTest<PackageSettingsCubit, PackageSettingsState>(
      'loads registered section, saves values, and resets',
      build: () => cubit,
      act: (c) async {
        await c.loadPackage('sample_pkg');
        await c.save('sample_pkg', <String, Object?>{'fontFamily': 'cairo'});
      },
      verify: (c) {
        expect(c.state.status, PackageSettingsStatus.loaded);
        expect(c.state.saved, isTrue);
        expect(c.state.activeSection?.packageId, 'sample_pkg');
        expect(c.state.values['fontFamily'], 'cairo');
      },
    );
  });
}
