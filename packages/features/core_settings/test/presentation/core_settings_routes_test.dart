import 'package:core_settings/core_settings.dart';
import 'package:feature_core_settings/feature_core_settings.dart';
import 'package:feature_core_settings/src/domain/usecases/company_usecases.dart';
import 'package:feature_core_settings/src/domain/usecases/package_settings_usecases.dart';
import 'package:feature_core_settings/src/presentation/bloc/companies_cubit.dart';
import 'package:feature_core_settings/src/presentation/bloc/package_settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:localization/localization.dart';
import 'package:storage/storage.dart';

void main() {
  test('CoreSettingsRoutes exposes canonical paths', () {
    expect(CoreSettingsRoutes.root, '/core-settings');
    expect(CoreSettingsRoutes.companies, '/core-settings/companies');
    expect(
      CoreSettingsRoutes.package('sample_pkg'),
      '/core-settings/package/sample_pkg',
    );
    expect(coreSettingsRoutes, hasLength(1));
  });

  testWidgets(
    'CoreSettingsScreen renders Arabic companies and dynamic sections',
    (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = PrefsPackageSettingsRepository(prefs)
        ..registerSection(
          const PackageSettingsSection(
            packageId: 'sample_pkg',
            title: 'إعدادات الحزمة التجريبية',
          ),
        );

      final sl = GetIt.instance;
      if (!sl.isRegistered<PackageSettingsCubit>()) {
        sl.registerFactory<PackageSettingsCubit>(
          () => PackageSettingsCubit(
            ListPackageSectionsUseCase(repo),
            GetRawPackageSettingsUseCase(repo),
            SaveRawPackageSettingsUseCase(repo),
            ResetRawPackageSettingsUseCase(repo),
          ),
        );
      }

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CoreSettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الإعدادات الأساسية'), findsOneWidget);
      expect(find.text('الشركات والعملات'), findsOneWidget);
      expect(find.text('إعدادات الحزمة التجريبية'), findsOneWidget);
    },
  );

  testWidgets(
    'CompaniesScreen creates company without disposing controller early',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final companyRepo = PrefsCompanySettingsRepository(prefs);

      final sl = GetIt.instance;
      if (!sl.isRegistered<CompaniesCubit>()) {
        sl.registerFactory<CompaniesCubit>(
          () => CompaniesCubit(
            ListCompaniesUseCase(companyRepo),
            GetActiveCompanyUseCase(companyRepo),
            CreateCompanyUseCase(companyRepo),
            SetActiveCompanyUseCase(companyRepo),
            AddCompanyCurrencyUseCase(companyRepo),
            SetDefaultCurrencyUseCase(companyRepo),
          ),
        );
      }

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CompaniesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create Company').first);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Acme Co');
      await tester.tap(find.text('Create Company').last);
      await tester.pumpAndSettle();

      expect(find.text('Acme Co'), findsOneWidget);
    },
  );

  testWidgets(
    'DynamicPackageSettingsScreen falls back safely when select value is stale',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'core_settings.pkg.stale_pkg': '{"fontFamily":"cairo"}',
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = PrefsPackageSettingsRepository(prefs)
        ..registerSection(
          const PackageSettingsSection(
            packageId: 'stale_pkg',
            title: 'Stale Select Test',
            fields: <SettingsFieldDefinition>[
              SettingsFieldDefinition(
                key: 'fontFamily',
                label: 'Font',
                type: SettingsFieldType.select,
                defaultValue: 'dejavu_sans',
                options: <String>['dejavu_sans', 'helvetica'],
              ),
            ],
          ),
        );

      final sl = GetIt.instance;
      if (sl.isRegistered<PackageSettingsCubit>()) {
        await sl.unregister<PackageSettingsCubit>();
      }
      sl.registerFactory<PackageSettingsCubit>(
        () => PackageSettingsCubit(
          ListPackageSectionsUseCase(repo),
          GetRawPackageSettingsUseCase(repo),
          SaveRawPackageSettingsUseCase(repo),
          ResetRawPackageSettingsUseCase(repo),
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DynamicPackageSettingsScreen(packageId: 'stale_pkg'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stale Select Test'), findsOneWidget);
      expect(find.text('dejavu_sans'), findsOneWidget);
    },
  );
}
