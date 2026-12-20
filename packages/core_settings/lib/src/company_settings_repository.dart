import 'dart:convert';

import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:storage/storage.dart';
import 'package:uuid/uuid.dart';

import 'models/company.dart';
import 'models/currency.dart';

/// Contract for creating, persisting, and querying companies and their
/// currencies across workspace packages.
abstract interface class CompanySettingsRepository {
  /// Scopes persisted companies and active-company selection to [accountId]
  /// (or guest scope when `null`/empty).
  void setAccountScope(String? accountId);

  /// Returns all persisted companies.
  Result<List<Company>> listCompanies();

  /// Returns the company matching [companyId], or [NotFoundFailure].
  Result<Company> getCompanyById(String companyId);

  /// Returns the currently active company, or `null` if none is selected.
  Result<Company?> getActiveCompany();

  /// Creates and persists a new company.
  Future<Result<Company>> createCompany({
    required String name,
    String? code,
    Currency? initialCurrency,
    bool setAsActive = true,
  });

  /// Updates an existing company's metadata.
  Future<Result<Company>> updateCompany(Company company);

  /// Deletes the company matching [companyId].
  Future<Result<void>> deleteCompany(String companyId);

  /// Marks the company matching [companyId] as the active company.
  Future<Result<Company>> setActiveCompany(String companyId);

  /// Adds a new currency to the company matching [companyId].
  Future<Result<Company>> addCurrencyToCompany({
    required String companyId,
    required String code,
    required String name,
    required String symbol,
    double exchangeRate = 1.0,
    int decimalPlaces = 2,
    bool isDefault = false,
  });

  /// Updates an existing currency inside the company matching [companyId].
  Future<Result<Company>> updateCompanyCurrency({
    required String companyId,
    required Currency currency,
  });

  /// Removes the currency matching [currencyId] from [companyId].
  Future<Result<Company>> removeCompanyCurrency({
    required String companyId,
    required String currencyId,
  });

  /// Marks [currencyId] as the default currency for [companyId].
  Future<Result<Company>> setDefaultCurrency({
    required String companyId,
    required String currencyId,
  });
}

/// [SharedPreferences]-backed implementation of [CompanySettingsRepository].
@LazySingleton(as: CompanySettingsRepository)
class PrefsCompanySettingsRepository implements CompanySettingsRepository {
  /// Creates a [PrefsCompanySettingsRepository].
  PrefsCompanySettingsRepository(this._prefs);

  static const String _companiesKey = 'core_settings.companies.v1';
  static const String _activeCompanyIdKey = 'core_settings.active_company_id';
  static const Uuid _uuid = Uuid();

  final SharedPreferences _prefs;
  String? _sanitizedAccountId;

  String get _resolvedCompaniesKey => _sanitizedAccountId == null
      ? _companiesKey
      : 'core_settings.acc.$_sanitizedAccountId.companies.v1';

  String get _resolvedActiveCompanyIdKey => _sanitizedAccountId == null
      ? _activeCompanyIdKey
      : 'core_settings.acc.$_sanitizedAccountId.active_company_id';

  @override
  void setAccountScope(String? accountId) {
    final trimmed = accountId?.trim();
    _sanitizedAccountId = (trimmed == null || trimmed.isEmpty)
        ? null
        : trimmed.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '_');
  }

  @override
  Result<List<Company>> listCompanies() {
    try {
      return Ok<List<Company>>(
        List<Company>.unmodifiable(_readCompanies()),
      );
    } on Object catch (error) {
      return Err<List<Company>>(
        UnknownFailure('Failed to read companies: $error'),
      );
    }
  }

  @override
  Result<Company> getCompanyById(String companyId) {
    final companiesResult = listCompanies();
    return switch (companiesResult) {
      Err<List<Company>>(:final failure) => Err<Company>(failure),
      Ok<List<Company>>(:final value) => _findCompany(value, companyId),
    };
  }

  @override
  Result<Company?> getActiveCompany() {
    final companiesResult = listCompanies();
    if (companiesResult is Err<List<Company>>) {
      return Err<Company?>(companiesResult.failure);
    }
    final companies = (companiesResult as Ok<List<Company>>).value;
    if (companies.isEmpty) {
      return const Ok<Company?>(null);
    }
    final activeId = _prefs.getString(_resolvedActiveCompanyIdKey);
    if (activeId == null) {
      return const Ok<Company?>(null);
    }
    for (final company in companies) {
      if (company.id == activeId) {
        return Ok<Company?>(company);
      }
    }
    return const Ok<Company?>(null);
  }

  @override
  Future<Result<Company>> createCompany({
    required String name,
    String? code,
    Currency? initialCurrency,
    bool setAsActive = true,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      return const Err<Company>(
        ValidationFailure('Company name cannot be empty'),
      );
    }

    final trimmedCode = code?.trim();
    final now = DateTime.now().toUtc();
    final currencies = <Currency>[
      if (initialCurrency != null)
        initialCurrency.copyWith(
          id: initialCurrency.id.isEmpty ? _uuid.v4() : initialCurrency.id,
          code: initialCurrency.code.trim().toUpperCase(),
          isDefault: true,
        ),
    ];

    final company = Company(
      id: _uuid.v4(),
      name: trimmedName,
      code: (trimmedCode == null || trimmedCode.isEmpty) ? null : trimmedCode,
      currencies: List<Currency>.unmodifiable(currencies),
      createdAt: now,
      updatedAt: now,
    );

    final companies = _readCompanies()..add(company);
    await _writeCompanies(companies);
    if (setAsActive || _prefs.getString(_resolvedActiveCompanyIdKey) == null) {
      await _prefs.setString(_resolvedActiveCompanyIdKey, company.id);
    }
    return Ok<Company>(company);
  }

  @override
  Future<Result<Company>> updateCompany(Company company) async {
    final trimmedName = company.name.trim();
    if (trimmedName.isEmpty) {
      return const Err<Company>(
        ValidationFailure('Company name cannot be empty'),
      );
    }

    final companies = _readCompanies();
    final index = companies.indexWhere((c) => c.id == company.id);
    if (index == -1) {
      return Err<Company>(
        NotFoundFailure('Company "${company.id}" not found'),
      );
    }

    final updated = company.copyWith(
      name: trimmedName,
      code: company.code?.trim(),
      updatedAt: DateTime.now().toUtc(),
    );
    companies[index] = updated;
    await _writeCompanies(companies);
    return Ok<Company>(updated);
  }

  @override
  Future<Result<void>> deleteCompany(String companyId) async {
    final companies = _readCompanies();
    final index = companies.indexWhere((c) => c.id == companyId);
    if (index == -1) {
      return Err<void>(NotFoundFailure('Company "$companyId" not found'));
    }

    companies.removeAt(index);
    await _writeCompanies(companies);
    if (_prefs.getString(_resolvedActiveCompanyIdKey) == companyId) {
      if (companies.isEmpty) {
        await _prefs.remove(_resolvedActiveCompanyIdKey);
      } else {
        await _prefs.setString(_resolvedActiveCompanyIdKey, companies.first.id);
      }
    }
    return const Ok<void>(null);
  }

  @override
  Future<Result<Company>> setActiveCompany(String companyId) async {
    final found = getCompanyById(companyId);
    if (found is Err<Company>) {
      return found;
    }
    await _prefs.setString(_resolvedActiveCompanyIdKey, companyId);
    return found;
  }

  @override
  Future<Result<Company>> addCurrencyToCompany({
    required String companyId,
    required String code,
    required String name,
    required String symbol,
    double exchangeRate = 1.0,
    int decimalPlaces = 2,
    bool isDefault = false,
  }) async {
    final normalizedCode = code.trim().toUpperCase();
    final trimmedName = name.trim();
    final trimmedSymbol = symbol.trim();
    final validationError = _validateCurrencyFields(
      code: normalizedCode,
      name: trimmedName,
      symbol: trimmedSymbol,
      exchangeRate: exchangeRate,
      decimalPlaces: decimalPlaces,
    );
    if (validationError != null) {
      return Err<Company>(validationError);
    }

    final companies = _readCompanies();
    final index = companies.indexWhere((c) => c.id == companyId);
    if (index == -1) {
      return Err<Company>(NotFoundFailure('Company "$companyId" not found'));
    }

    final company = companies[index];
    final duplicate = company.currencies.any(
      (c) => c.code.toUpperCase() == normalizedCode,
    );
    if (duplicate) {
      return Err<Company>(
        ValidationFailure(
          'Currency "$normalizedCode" already exists in company '
          '"${company.name}"',
        ),
      );
    }

    final shouldBeDefault = isDefault || company.currencies.isEmpty;
    final newCurrency = Currency(
      id: _uuid.v4(),
      code: normalizedCode,
      name: trimmedName,
      symbol: trimmedSymbol,
      exchangeRate: exchangeRate,
      decimalPlaces: decimalPlaces,
      isDefault: shouldBeDefault,
    );

    final updatedCurrencies = <Currency>[
      for (final existing in company.currencies)
        shouldBeDefault ? existing.copyWith(isDefault: false) : existing,
      newCurrency,
    ];

    final updatedCompany = company.copyWith(
      currencies: List<Currency>.unmodifiable(updatedCurrencies),
      updatedAt: DateTime.now().toUtc(),
    );
    companies[index] = updatedCompany;
    await _writeCompanies(companies);
    return Ok<Company>(updatedCompany);
  }

  @override
  Future<Result<Company>> updateCompanyCurrency({
    required String companyId,
    required Currency currency,
  }) async {
    final normalizedCode = currency.code.trim().toUpperCase();
    final trimmedName = currency.name.trim();
    final trimmedSymbol = currency.symbol.trim();
    final validationError = _validateCurrencyFields(
      code: normalizedCode,
      name: trimmedName,
      symbol: trimmedSymbol,
      exchangeRate: currency.exchangeRate,
      decimalPlaces: currency.decimalPlaces,
    );
    if (validationError != null) {
      return Err<Company>(validationError);
    }

    final companies = _readCompanies();
    final companyIndex = companies.indexWhere((c) => c.id == companyId);
    if (companyIndex == -1) {
      return Err<Company>(NotFoundFailure('Company "$companyId" not found'));
    }

    final company = companies[companyIndex];
    final currencyIndex = company.currencies.indexWhere(
      (c) => c.id == currency.id,
    );
    if (currencyIndex == -1) {
      return Err<Company>(
        NotFoundFailure('Currency "${currency.id}" not found'),
      );
    }

    final duplicateCode = company.currencies.any(
      (c) => c.id != currency.id && c.code.toUpperCase() == normalizedCode,
    );
    if (duplicateCode) {
      return Err<Company>(
        ValidationFailure(
          'Currency "$normalizedCode" already exists in company '
          '"${company.name}"',
        ),
      );
    }

    final normalizedCurrency = currency.copyWith(
      code: normalizedCode,
      name: trimmedName,
      symbol: trimmedSymbol,
    );

    final updatedCurrencies = <Currency>[
      for (var i = 0; i < company.currencies.length; i++)
        if (i == currencyIndex)
          normalizedCurrency
        else if (normalizedCurrency.isDefault)
          company.currencies[i].copyWith(isDefault: false)
        else
          company.currencies[i],
    ];

    final updatedCompany = company.copyWith(
      currencies: List<Currency>.unmodifiable(updatedCurrencies),
      updatedAt: DateTime.now().toUtc(),
    );
    companies[companyIndex] = updatedCompany;
    await _writeCompanies(companies);
    return Ok<Company>(updatedCompany);
  }

  @override
  Future<Result<Company>> removeCompanyCurrency({
    required String companyId,
    required String currencyId,
  }) async {
    final companies = _readCompanies();
    final companyIndex = companies.indexWhere((c) => c.id == companyId);
    if (companyIndex == -1) {
      return Err<Company>(NotFoundFailure('Company "$companyId" not found'));
    }

    final company = companies[companyIndex];
    final targetIndex = company.currencies.indexWhere(
      (c) => c.id == currencyId,
    );
    if (targetIndex == -1) {
      return Err<Company>(NotFoundFailure('Currency "$currencyId" not found'));
    }

    final remaining = <Currency>[
      for (var i = 0; i < company.currencies.length; i++)
        if (i != targetIndex) company.currencies[i],
    ];

    if (remaining.isNotEmpty && !remaining.any((c) => c.isDefault)) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }

    final updatedCompany = company.copyWith(
      currencies: List<Currency>.unmodifiable(remaining),
      updatedAt: DateTime.now().toUtc(),
    );
    companies[companyIndex] = updatedCompany;
    await _writeCompanies(companies);
    return Ok<Company>(updatedCompany);
  }

  @override
  Future<Result<Company>> setDefaultCurrency({
    required String companyId,
    required String currencyId,
  }) async {
    final companies = _readCompanies();
    final companyIndex = companies.indexWhere((c) => c.id == companyId);
    if (companyIndex == -1) {
      return Err<Company>(NotFoundFailure('Company "$companyId" not found'));
    }

    final company = companies[companyIndex];
    final hasCurrency = company.currencies.any((c) => c.id == currencyId);
    if (!hasCurrency) {
      return Err<Company>(NotFoundFailure('Currency "$currencyId" not found'));
    }

    final updatedCurrencies = <Currency>[
      for (final currency in company.currencies)
        currency.copyWith(isDefault: currency.id == currencyId),
    ];

    final updatedCompany = company.copyWith(
      currencies: List<Currency>.unmodifiable(updatedCurrencies),
      updatedAt: DateTime.now().toUtc(),
    );
    companies[companyIndex] = updatedCompany;
    await _writeCompanies(companies);
    return Ok<Company>(updatedCompany);
  }

  ValidationFailure? _validateCurrencyFields({
    required String code,
    required String name,
    required String symbol,
    required double exchangeRate,
    required int decimalPlaces,
  }) {
    if (code.isEmpty) {
      return const ValidationFailure('Currency code cannot be empty');
    }
    if (name.isEmpty) {
      return const ValidationFailure('Currency name cannot be empty');
    }
    if (symbol.isEmpty) {
      return const ValidationFailure('Currency symbol cannot be empty');
    }
    if (exchangeRate <= 0) {
      return const ValidationFailure('Exchange rate must be greater than zero');
    }
    if (decimalPlaces < 0) {
      return const ValidationFailure('Decimal places cannot be negative');
    }
    return null;
  }

  Result<Company> _findCompany(List<Company> companies, String companyId) {
    for (final company in companies) {
      if (company.id == companyId) {
        return Ok<Company>(company);
      }
    }
    return Err<Company>(NotFoundFailure('Company "$companyId" not found'));
  }

  List<Company> _readCompanies() {
    final raw = _prefs.getString(_resolvedCompaniesKey);
    if (raw == null || raw.isEmpty) return <Company>[];
    final decoded = jsonDecode(raw) as List<Object?>;
    return decoded
        .whereType<Map<String, Object?>>()
        .map(Company.fromJson)
        .toList();
  }

  Future<void> _writeCompanies(List<Company> companies) async {
    final encoded = jsonEncode(
      companies.map((company) => company.toJson()).toList(growable: false),
    );
    await _prefs.setString(_resolvedCompaniesKey, encoded);
  }
}
