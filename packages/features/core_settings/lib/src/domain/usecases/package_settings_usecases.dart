import 'package:architecture/architecture.dart';
import 'package:core_settings/core_settings.dart';
import 'package:injectable/injectable.dart';

/// Input parameters for [SaveRawPackageSettingsUseCase].
final class SaveRawPackageSettingsParams {
  /// Creates [SaveRawPackageSettingsParams].
  const SaveRawPackageSettingsParams({
    required this.packageId,
    required this.values,
  });

  final String packageId;
  final Map<String, Object?> values;
}

/// Lists all dynamic [PackageSettingsSection]s registered by workspace
/// packages.
@injectable
class ListPackageSectionsUseCase
    extends NoParamUseCase<List<PackageSettingsSection>> {
  /// Creates a [ListPackageSectionsUseCase].
  const ListPackageSectionsUseCase(this._repository);

  final PackageSettingsRepository _repository;

  @override
  Future<Result<List<PackageSettingsSection>>> call([
    NoParams param = noParams,
  ]) async => Ok<List<PackageSettingsSection>>(_repository.listSections());
}

/// Reads persisted raw settings for a given `packageId`.
@injectable
class GetRawPackageSettingsUseCase
    extends UseCase<String, Map<String, Object?>> {
  /// Creates a [GetRawPackageSettingsUseCase].
  const GetRawPackageSettingsUseCase(this._repository);

  final PackageSettingsRepository _repository;

  @override
  Future<Result<Map<String, Object?>>> call(String param) async =>
      _repository.getRawSettings(param);
}

/// Saves raw settings for a given `packageId`.
@injectable
class SaveRawPackageSettingsUseCase
    extends UseCase<SaveRawPackageSettingsParams, Map<String, Object?>> {
  /// Creates a [SaveRawPackageSettingsUseCase].
  const SaveRawPackageSettingsUseCase(this._repository);

  final PackageSettingsRepository _repository;

  @override
  Future<Result<Map<String, Object?>>> call(
    SaveRawPackageSettingsParams param,
  ) => _repository.saveRawSettings(param.packageId, param.values);
}

/// Resets raw settings for a given `packageId` back to section defaults.
@injectable
class ResetRawPackageSettingsUseCase
    extends UseCase<String, Map<String, Object?>> {
  /// Creates a [ResetRawPackageSettingsUseCase].
  const ResetRawPackageSettingsUseCase(this._repository);

  final PackageSettingsRepository _repository;

  @override
  Future<Result<Map<String, Object?>>> call(String param) =>
      _repository.resetRawSettings(param);
}
