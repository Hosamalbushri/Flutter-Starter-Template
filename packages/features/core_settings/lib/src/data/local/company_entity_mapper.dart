import 'dart:convert';

import 'package:core_settings/core_settings.dart';
import 'package:database/database.dart';

import '../models/company_dto.dart';

/// Maps between ObjectBox [CompanyEntity], domain [Company], and [CompanyDto].
abstract final class CompanyEntityMapper {
  /// Converts a [CompanyEntity] to a domain [Company].
  static Company toDomain(CompanyEntity entity) {
    final decoded = jsonDecode(entity.currenciesJson) as List<Object?>;
    final currencies = decoded
        .whereType<Map<String, Object?>>()
        .map(Currency.fromJson)
        .toList(growable: false);
    return Company(
      id: entity.uuid,
      name: entity.name,
      code: entity.code,
      currencies: currencies,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }

  /// Converts a domain [Company] to an ObjectBox [CompanyEntity].
  static CompanyEntity toEntity(
    Company company, {
    bool isActive = false,
    int syncStateCode = 0,
    int rev = 0,
  }) {
    return CompanyEntity(
      uuid: company.id,
      name: company.name,
      code: company.code,
      currenciesJson: jsonEncode(
        company.currencies
            .map((currency) => currency.toJson())
            .toList(growable: false),
      ),
      isActive: isActive,
      createdAt: company.createdAt,
      updatedAt: company.updatedAt,
      syncStateCode: syncStateCode,
      rev: rev,
    );
  }

  /// Converts a server [CompanyDto] to a [CompanyEntity].
  static CompanyEntity fromDto(CompanyDto dto, {int syncStateCode = 0}) {
    return CompanyEntity(
      uuid: dto.id,
      name: dto.name,
      code: dto.code,
      currenciesJson: jsonEncode(dto.currencies),
      isActive: dto.isActive,
      createdAt: dto.createdAt ?? dto.updatedAt,
      updatedAt: dto.updatedAt,
      serverUpdatedAt: dto.updatedAt,
      syncStateCode: syncStateCode,
      rev: dto.rev,
    );
  }
}
