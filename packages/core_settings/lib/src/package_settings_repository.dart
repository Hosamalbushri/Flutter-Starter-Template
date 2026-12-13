import 'dart:convert';

import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';
import 'package:storage/storage.dart';

/// Supported input field types for dynamic package settings rendering.
enum SettingsFieldType { text, number, toggle, select }

/// Declarative definition of a single configurable setting field owned by a
/// workspace package.
@immutable
class SettingsFieldDefinition {
  /// Creates a [SettingsFieldDefinition].
  const SettingsFieldDefinition({
    required this.key,
    required this.label,
    this.hint,
    this.type = SettingsFieldType.text,
    this.defaultValue,
    this.options = const <String>[],
  });

  /// JSON key under which this field is stored.
  final String key;

  /// Human-readable field label.
  final String label;

  /// Optional helper/hint text.
  final String? hint;

  /// Visual input type.
  final SettingsFieldType type;

  /// Default value when no persisted override exists.
  final Object? defaultValue;

  /// Allowed values when [type] is [SettingsFieldType.select].
  final List<String> options;
}

/// Declarative settings section contributed by an owning package so
/// `feature_core_settings` can render it dynamically without depending on it.
@immutable
class PackageSettingsSection {
  /// Creates a [PackageSettingsSection].
  const PackageSettingsSection({
    required this.packageId,
    required this.title,
    this.subtitle,
    this.fields = const <SettingsFieldDefinition>[],
  });

  /// Unique identifier of the owning package (e.g. `document_engine`).
  final String packageId;

  /// Section display title.
  final String title;

  /// Optional section subtitle.
  final String? subtitle;

  /// Ordered list of fields rendered for this package.
  final List<SettingsFieldDefinition> fields;

  /// Builds a default JSON map from [fields].
  Map<String, Object?> buildDefaults() {
    return <String, Object?>{
      for (final field in fields)
        if (field.defaultValue != null) field.key: field.defaultValue,
    };
  }
}

/// Typed schema descriptor allowing any workspace package to define,
/// serialize, and default its own settings inside `core_settings`.
@immutable
class PackageSettingsDescriptor<T> {
  /// Creates a [PackageSettingsDescriptor].
  const PackageSettingsDescriptor({
    required this.packageId,
    required this.defaultValue,
    required this.fromJson,
    required this.toJson,
  });

  /// Unique identifier of the owning package (e.g. `document_engine`).
  final String packageId;

  /// Default settings value returned when no persisted override exists.
  final T defaultValue;

  /// Deserializes a JSON map into [T].
  final T Function(Map<String, Object?> json) fromJson;

  /// Serializes [T] into a JSON map.
  final Map<String, Object?> Function(T value) toJson;
}

/// Persists and resolves package-specific settings across workspace packages.
abstract interface class PackageSettingsRepository {
  /// Registers a [PackageSettingsDescriptor] so its `packageId` and defaults
  /// can be discovered at runtime.
  void register<T>(PackageSettingsDescriptor<T> descriptor);

  /// Registers a dynamic [PackageSettingsSection] contributed by a package.
  void registerSection(PackageSettingsSection section);

  /// Returns all registered package IDs.
  List<String> listRegisteredPackageIds();

  /// Returns all registered [PackageSettingsSection]s.
  List<PackageSettingsSection> listSections();

  /// Loads persisted settings for [descriptor], falling back to
  /// [PackageSettingsDescriptor.defaultValue].
  Result<T> getSettings<T>(PackageSettingsDescriptor<T> descriptor);

  /// Persists [value] for [descriptor].
  Future<Result<T>> saveSettings<T>(
    PackageSettingsDescriptor<T> descriptor,
    T value,
  );

  /// Clears persisted overrides for [descriptor] and returns its default value.
  Future<Result<T>> resetSettings<T>(PackageSettingsDescriptor<T> descriptor);

  /// Returns raw JSON settings for [packageId], or an empty map if unset.
  Result<Map<String, Object?>> getRawSettings(String packageId);

  /// Persists raw JSON settings for [packageId].
  Future<Result<Map<String, Object?>>> saveRawSettings(
    String packageId,
    Map<String, Object?> json,
  );

  /// Clears raw JSON settings for [packageId] and returns an empty map (or the
  /// registered section's defaults).
  Future<Result<Map<String, Object?>>> resetRawSettings(String packageId);
}

/// [SharedPreferences]-backed implementation of [PackageSettingsRepository].
@LazySingleton(as: PackageSettingsRepository)
class PrefsPackageSettingsRepository implements PackageSettingsRepository {
  /// Creates a [PrefsPackageSettingsRepository].
  PrefsPackageSettingsRepository(this._prefs);

  static const String _keyPrefix = 'core_settings.pkg.';

  final SharedPreferences _prefs;
  final Map<String, PackageSettingsDescriptor<Object?>> _descriptors =
      <String, PackageSettingsDescriptor<Object?>>{};
  final Map<String, PackageSettingsSection> _sections =
      <String, PackageSettingsSection>{};

  @override
  void register<T>(PackageSettingsDescriptor<T> descriptor) {
    final normalizedId = descriptor.packageId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError.value(
        descriptor.packageId,
        'packageId',
        'Package ID cannot be empty',
      );
    }
    _descriptors[normalizedId] = PackageSettingsDescriptor<Object?>(
      packageId: normalizedId,
      defaultValue: descriptor.defaultValue,
      fromJson: (json) => descriptor.fromJson(json),
      toJson: (value) => descriptor.toJson(value as T),
    );
  }

  @override
  void registerSection(PackageSettingsSection section) {
    final normalizedId = section.packageId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError.value(
        section.packageId,
        'packageId',
        'Package ID cannot be empty',
      );
    }
    _sections[normalizedId] = section;
  }

  @override
  List<String> listRegisteredPackageIds() =>
      List<String>.unmodifiable(_descriptors.keys);

  @override
  List<PackageSettingsSection> listSections() =>
      List<PackageSettingsSection>.unmodifiable(_sections.values);

  @override
  Result<T> getSettings<T>(PackageSettingsDescriptor<T> descriptor) {
    final normalizedId = descriptor.packageId.trim();
    if (normalizedId.isEmpty) {
      return Err<T>(
        const ValidationFailure('Package ID cannot be empty'),
      );
    }
    final rawResult = getRawSettings(normalizedId);
    return switch (rawResult) {
      Err<Map<String, Object?>>(:final failure) => Err<T>(failure),
      Ok<Map<String, Object?>>(:final value) => _decodeDescriptor(
        descriptor,
        value,
      ),
    };
  }

  @override
  Future<Result<T>> saveSettings<T>(
    PackageSettingsDescriptor<T> descriptor,
    T value,
  ) async {
    final normalizedId = descriptor.packageId.trim();
    if (normalizedId.isEmpty) {
      return Err<T>(
        const ValidationFailure('Package ID cannot be empty'),
      );
    }
    try {
      final json = descriptor.toJson(value);
      await _prefs.setString(_storageKey(normalizedId), jsonEncode(json));
      return Ok<T>(value);
    } on Object catch (error) {
      return Err<T>(
        UnknownFailure('Failed to save settings for "$normalizedId": $error'),
      );
    }
  }

  @override
  Future<Result<T>> resetSettings<T>(
    PackageSettingsDescriptor<T> descriptor,
  ) async {
    final normalizedId = descriptor.packageId.trim();
    if (normalizedId.isEmpty) {
      return Err<T>(
        const ValidationFailure('Package ID cannot be empty'),
      );
    }
    await _prefs.remove(_storageKey(normalizedId));
    return Ok<T>(descriptor.defaultValue);
  }

  @override
  Result<Map<String, Object?>> getRawSettings(String packageId) {
    final normalizedId = packageId.trim();
    if (normalizedId.isEmpty) {
      return const Err<Map<String, Object?>>(
        ValidationFailure('Package ID cannot be empty'),
      );
    }
    try {
      final raw = _prefs.getString(_storageKey(normalizedId));
      if (raw == null || raw.isEmpty) {
        final defaults =
            _sections[normalizedId]?.buildDefaults() ??
            const <String, Object?>{};
        return Ok<Map<String, Object?>>(
          Map<String, Object?>.unmodifiable(defaults),
        );
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const Err<Map<String, Object?>>(
          ValidationFailure('Persisted package settings must be a JSON object'),
        );
      }
      return Ok<Map<String, Object?>>(
        Map<String, Object?>.unmodifiable(
          decoded.map(
            (key, value) => MapEntry<String, Object?>(key.toString(), value),
          ),
        ),
      );
    } on Object catch (error) {
      return Err<Map<String, Object?>>(
        UnknownFailure('Failed to read settings for "$normalizedId": $error'),
      );
    }
  }

  @override
  Future<Result<Map<String, Object?>>> saveRawSettings(
    String packageId,
    Map<String, Object?> json,
  ) async {
    final normalizedId = packageId.trim();
    if (normalizedId.isEmpty) {
      return const Err<Map<String, Object?>>(
        ValidationFailure('Package ID cannot be empty'),
      );
    }
    try {
      await _prefs.setString(_storageKey(normalizedId), jsonEncode(json));
      return Ok<Map<String, Object?>>(Map<String, Object?>.unmodifiable(json));
    } on Object catch (error) {
      return Err<Map<String, Object?>>(
        UnknownFailure('Failed to save settings for "$normalizedId": $error'),
      );
    }
  }

  @override
  Future<Result<Map<String, Object?>>> resetRawSettings(
    String packageId,
  ) async {
    final normalizedId = packageId.trim();
    if (normalizedId.isEmpty) {
      return const Err<Map<String, Object?>>(
        ValidationFailure('Package ID cannot be empty'),
      );
    }
    await _prefs.remove(_storageKey(normalizedId));
    final defaults =
        _sections[normalizedId]?.buildDefaults() ?? const <String, Object?>{};
    return Ok<Map<String, Object?>>(
      Map<String, Object?>.unmodifiable(defaults),
    );
  }

  Result<T> _decodeDescriptor<T>(
    PackageSettingsDescriptor<T> descriptor,
    Map<String, Object?> json,
  ) {
    if (json.isEmpty) {
      return Ok<T>(descriptor.defaultValue);
    }
    try {
      return Ok<T>(descriptor.fromJson(json));
    } on Object catch (error) {
      return Err<T>(
        UnknownFailure(
          'Failed to decode settings for "${descriptor.packageId}": $error',
        ),
      );
    }
  }

  String _storageKey(String packageId) => '$_keyPrefix$packageId';
}
