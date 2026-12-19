import 'package:architecture/architecture.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/usecases/package_settings_usecases.dart';

/// Status of [PackageSettingsCubit].
enum PackageSettingsStatus { initial, loading, loaded, saving, error }

/// Immutable state for rendering and editing registered package settings.
final class PackageSettingsState {
  /// Creates a [PackageSettingsState].
  const PackageSettingsState({
    this.status = PackageSettingsStatus.initial,
    this.sections = const <PackageSettingsSection>[],
    this.activeSection,
    this.values = const <String, Object?>{},
    this.errorMessage,
    this.saved = false,
  });

  final PackageSettingsStatus status;
  final List<PackageSettingsSection> sections;
  final PackageSettingsSection? activeSection;
  final Map<String, Object?> values;
  final String? errorMessage;
  final bool saved;

  /// Returns a copy with overridden fields.
  PackageSettingsState copyWith({
    PackageSettingsStatus? status,
    List<PackageSettingsSection>? sections,
    PackageSettingsSection? activeSection,
    bool clearActiveSection = false,
    Map<String, Object?>? values,
    String? errorMessage,
    bool clearError = false,
    bool? saved,
  }) {
    return PackageSettingsState(
      status: status ?? this.status,
      sections: sections ?? this.sections,
      activeSection: clearActiveSection
          ? null
          : (activeSection ?? this.activeSection),
      values: values ?? this.values,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      saved: saved ?? false,
    );
  }
}

/// Generic Cubit that displays and edits any [PackageSettingsSection]
/// registered in `core_settings` without depending on the owning package.
@injectable
class PackageSettingsCubit extends Cubit<PackageSettingsState> {
  /// Creates a [PackageSettingsCubit].
  PackageSettingsCubit(
    this._listSections,
    this._getRawSettings,
    this._saveRawSettings,
    this._resetRawSettings,
  ) : super(const PackageSettingsState());

  final ListPackageSectionsUseCase _listSections;
  final GetRawPackageSettingsUseCase _getRawSettings;
  final SaveRawPackageSettingsUseCase _saveRawSettings;
  final ResetRawPackageSettingsUseCase _resetRawSettings;

  /// Loads all registered package sections.
  Future<void> loadSections() async {
    emit(
      state.copyWith(status: PackageSettingsStatus.loading, clearError: true),
    );
    final result = await _listSections(noParams);
    switch (result) {
      case Err<List<PackageSettingsSection>>(:final failure):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.error,
            errorMessage: failure.message,
          ),
        );
      case Ok<List<PackageSettingsSection>>(:final value):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.loaded,
            sections: value,
          ),
        );
    }
  }

  /// Loads the section and current values for [packageId].
  Future<void> loadPackage(String packageId) async {
    emit(
      state.copyWith(status: PackageSettingsStatus.loading, clearError: true),
    );
    final sectionsResult = await _listSections(noParams);
    final sections = switch (sectionsResult) {
      Ok<List<PackageSettingsSection>>(:final value) => value,
      Err<List<PackageSettingsSection>>() => const <PackageSettingsSection>[],
    };

    PackageSettingsSection? matched;
    for (final section in sections) {
      if (section.packageId == packageId) {
        matched = section;
        break;
      }
    }

    final rawResult = await _getRawSettings(packageId);
    switch (rawResult) {
      case Err<Map<String, Object?>>(:final failure):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.error,
            sections: sections,
            activeSection: matched,
            clearActiveSection: matched == null,
            errorMessage: failure.message,
          ),
        );
      case Ok<Map<String, Object?>>(:final value):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.loaded,
            sections: sections,
            activeSection: matched,
            clearActiveSection: matched == null,
            values: value,
          ),
        );
    }
  }

  /// Persists [values] for [packageId].
  Future<void> save(String packageId, Map<String, Object?> values) async {
    emit(
      state.copyWith(status: PackageSettingsStatus.saving, clearError: true),
    );
    final result = await _saveRawSettings(
      SaveRawPackageSettingsParams(packageId: packageId, values: values),
    );
    switch (result) {
      case Err<Map<String, Object?>>(:final failure):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.error,
            errorMessage: failure.message,
          ),
        );
      case Ok<Map<String, Object?>>(:final value):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.loaded,
            values: value,
            saved: true,
          ),
        );
    }
  }

  /// Resets settings for [packageId] to defaults.
  Future<void> reset(String packageId) async {
    final result = await _resetRawSettings(packageId);
    switch (result) {
      case Err<Map<String, Object?>>(:final failure):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.error,
            errorMessage: failure.message,
          ),
        );
      case Ok<Map<String, Object?>>(:final value):
        emit(
          state.copyWith(
            status: PackageSettingsStatus.loaded,
            values: value,
            saved: true,
          ),
        );
    }
  }
}
