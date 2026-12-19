import 'package:architecture/architecture.dart';
import 'package:core_settings/core_settings.dart';
import 'package:injectable/injectable.dart';

/// Input parameters for [CreateCompanyUseCase].
final class CreateCompanyParams {
  /// Creates [CreateCompanyParams].
  const CreateCompanyParams({
    required this.name,
    this.code,
    this.initialCurrency,
    this.setAsActive = true,
  });

  final String name;
  final String? code;
  final Currency? initialCurrency;
  final bool setAsActive;
}

/// Input parameters for [AddCompanyCurrencyUseCase].
final class AddCurrencyParams {
  /// Creates [AddCurrencyParams].
  const AddCurrencyParams({
    required this.companyId,
    required this.code,
    required this.name,
    required this.symbol,
    this.exchangeRate = 1.0,
    this.decimalPlaces = 2,
    this.isDefault = false,
  });

  final String companyId;
  final String code;
  final String name;
  final String symbol;
  final double exchangeRate;
  final int decimalPlaces;
  final bool isDefault;
}

/// Input parameters for [SetDefaultCurrencyUseCase].
final class SetDefaultCurrencyParams {
  /// Creates [SetDefaultCurrencyParams].
  const SetDefaultCurrencyParams({
    required this.companyId,
    required this.currencyId,
  });

  final String companyId;
  final String currencyId;
}

/// Lists all persisted companies.
@injectable
class ListCompaniesUseCase extends NoParamUseCase<List<Company>> {
  /// Creates a [ListCompaniesUseCase].
  const ListCompaniesUseCase(this._repository);

  final CompanySettingsRepository _repository;

  @override
  Future<Result<List<Company>>> call([NoParams param = noParams]) async =>
      _repository.listCompanies();
}

/// Returns the currently active company, if any.
@injectable
class GetActiveCompanyUseCase extends NoParamUseCase<Company?> {
  /// Creates a [GetActiveCompanyUseCase].
  const GetActiveCompanyUseCase(this._repository);

  final CompanySettingsRepository _repository;

  @override
  Future<Result<Company?>> call([NoParams param = noParams]) async =>
      _repository.getActiveCompany();
}

/// Creates a new company.
@injectable
class CreateCompanyUseCase extends UseCase<CreateCompanyParams, Company> {
  /// Creates a [CreateCompanyUseCase].
  const CreateCompanyUseCase(this._repository);

  final CompanySettingsRepository _repository;

  @override
  Future<Result<Company>> call(CreateCompanyParams param) =>
      _repository.createCompany(
        name: param.name,
        code: param.code,
        initialCurrency: param.initialCurrency,
        setAsActive: param.setAsActive,
      );
}

/// Marks a company as active.
@injectable
class SetActiveCompanyUseCase extends UseCase<String, Company> {
  /// Creates a [SetActiveCompanyUseCase].
  const SetActiveCompanyUseCase(this._repository);

  final CompanySettingsRepository _repository;

  @override
  Future<Result<Company>> call(String param) =>
      _repository.setActiveCompany(param);
}

/// Adds a currency to an existing company.
@injectable
class AddCompanyCurrencyUseCase extends UseCase<AddCurrencyParams, Company> {
  /// Creates an [AddCompanyCurrencyUseCase].
  const AddCompanyCurrencyUseCase(this._repository);

  final CompanySettingsRepository _repository;

  @override
  Future<Result<Company>> call(AddCurrencyParams param) =>
      _repository.addCurrencyToCompany(
        companyId: param.companyId,
        code: param.code,
        name: param.name,
        symbol: param.symbol,
        exchangeRate: param.exchangeRate,
        decimalPlaces: param.decimalPlaces,
        isDefault: param.isDefault,
      );
}

/// Sets the default currency for a company.
@injectable
class SetDefaultCurrencyUseCase
    extends UseCase<SetDefaultCurrencyParams, Company> {
  /// Creates a [SetDefaultCurrencyUseCase].
  const SetDefaultCurrencyUseCase(this._repository);

  final CompanySettingsRepository _repository;

  @override
  Future<Result<Company>> call(SetDefaultCurrencyParams param) =>
      _repository.setDefaultCurrency(
        companyId: param.companyId,
        currencyId: param.currencyId,
      );
}
