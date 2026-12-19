import 'package:architecture/architecture.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/usecases/company_usecases.dart';

/// Status of [CompaniesCubit] operations.
enum CompaniesStatus { initial, loading, loaded, error }

/// Immutable state for managing companies and their currencies.
final class CompaniesState {
  /// Creates a [CompaniesState].
  const CompaniesState({
    this.status = CompaniesStatus.initial,
    this.companies = const <Company>[],
    this.activeCompany,
    this.errorMessage,
  });

  final CompaniesStatus status;
  final List<Company> companies;
  final Company? activeCompany;
  final String? errorMessage;

  /// Returns a copy with overridden fields.
  CompaniesState copyWith({
    CompaniesStatus? status,
    List<Company>? companies,
    Company? activeCompany,
    bool clearActiveCompany = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CompaniesState(
      status: status ?? this.status,
      companies: companies ?? this.companies,
      activeCompany: clearActiveCompany
          ? null
          : (activeCompany ?? this.activeCompany),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages companies and their currencies in the presentation layer.
@injectable
class CompaniesCubit extends Cubit<CompaniesState> {
  /// Creates a [CompaniesCubit].
  CompaniesCubit(
    this._listCompanies,
    this._getActiveCompany,
    this._createCompany,
    this._setActiveCompany,
    this._addCurrency,
    this._setDefaultCurrency,
  ) : super(const CompaniesState());

  final ListCompaniesUseCase _listCompanies;
  final GetActiveCompanyUseCase _getActiveCompany;
  final CreateCompanyUseCase _createCompany;
  final SetActiveCompanyUseCase _setActiveCompany;
  final AddCompanyCurrencyUseCase _addCurrency;
  final SetDefaultCurrencyUseCase _setDefaultCurrency;

  /// Loads all companies and the active company.
  Future<void> load() async {
    emit(state.copyWith(status: CompaniesStatus.loading, clearError: true));
    final listResult = await _listCompanies(noParams);
    final activeResult = await _getActiveCompany(noParams);

    switch (listResult) {
      case Err<List<Company>>(:final failure):
        emit(
          state.copyWith(
            status: CompaniesStatus.error,
            errorMessage: failure.message,
          ),
        );
      case Ok<List<Company>>(:final value):
        final active = switch (activeResult) {
          Ok<Company?>(value: final current) => current,
          Err<Company?>() => null,
        };
        emit(
          state.copyWith(
            status: CompaniesStatus.loaded,
            companies: value,
            activeCompany: active,
            clearActiveCompany: active == null,
            clearError: true,
          ),
        );
    }
  }

  /// Creates a new company and refreshes the list.
  Future<void> createCompany({
    required String name,
    String? code,
  }) async {
    final result = await _createCompany(
      CreateCompanyParams(name: name, code: code),
    );
    switch (result) {
      case Err<Company>(:final failure):
        emit(state.copyWith(errorMessage: failure.message));
      case Ok<Company>():
        await load();
    }
  }

  /// Marks [companyId] as the active company.
  Future<void> setActiveCompany(String companyId) async {
    final result = await _setActiveCompany(companyId);
    switch (result) {
      case Err<Company>(:final failure):
        emit(state.copyWith(errorMessage: failure.message));
      case Ok<Company>():
        await load();
    }
  }

  /// Adds a currency to [companyId].
  Future<void> addCurrency({
    required String companyId,
    required String code,
    required String name,
    required String symbol,
    double exchangeRate = 1.0,
    bool isDefault = false,
  }) async {
    final result = await _addCurrency(
      AddCurrencyParams(
        companyId: companyId,
        code: code,
        name: name,
        symbol: symbol,
        exchangeRate: exchangeRate,
        isDefault: isDefault,
      ),
    );
    switch (result) {
      case Err<Company>(:final failure):
        emit(state.copyWith(errorMessage: failure.message));
      case Ok<Company>():
        await load();
    }
  }

  /// Sets [currencyId] as default for [companyId].
  Future<void> setDefaultCurrency({
    required String companyId,
    required String currencyId,
  }) async {
    final result = await _setDefaultCurrency(
      SetDefaultCurrencyParams(companyId: companyId, currencyId: currencyId),
    );
    switch (result) {
      case Err<Company>(:final failure):
        emit(state.copyWith(errorMessage: failure.message));
      case Ok<Company>():
        await load();
    }
  }
}
