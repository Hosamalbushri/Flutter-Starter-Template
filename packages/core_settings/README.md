# core_settings

Optional infrastructure package (`PackageCategory.infrastructureService`, Layer 2) providing:

- **App-wide Core Settings & Shared Data (`CoreSettingsService`)**: Builds `SharedAppData` from `EnvConfig` and active company defaults.
- **Company & Currency Management (`CompanySettingsRepository`)**: Create, update, delete, and activate companies, plus manage per-company currencies and default currency selection, persisted via `storage` (`SharedPreferences`).
- **Generic Per-Package Settings (`PackageSettingsRepository`)**: Allows any workspace package to define a `PackageSettingsDescriptor<T>` and persist/read/reset its own typed settings without coupling `core_settings` to other packages.

## Usage

```dart
final repo = getIt<CompanySettingsRepository>();
final result = await repo.createCompany(
  name: 'NexaBiz',
  code: 'NBZ',
);

final pkgRepo = getIt<PackageSettingsRepository>();
final settings = pkgRepo.getSettings(myDescriptor);
```
