import 'package:config/config.dart';
import 'package:injectable/injectable.dart';

import 'models/company.dart';

/// Immutable application-wide settings shared across workspace packages.
class CoreSettingsConfig {
  /// Creates a [CoreSettingsConfig].
  const CoreSettingsConfig({
    required this.environment,
    required this.apiBaseUrl,
    this.defaultPageSize = 20,
    this.requestTimeout = const Duration(seconds: 10),
    this.metadata = const <String, Object?>{},
  });

  /// Active runtime environment name (e.g. `dev`, `staging`, `prod`).
  final String environment;

  /// Base URL for backend requests.
  final String apiBaseUrl;

  /// Default page size used by paginated list queries across features.
  final int defaultPageSize;

  /// Default request timeout shared across packages.
  final Duration requestTimeout;

  /// Extensible key-value settings map for package-specific defaults.
  final Map<String, Object?> metadata;

  /// Returns a copy of this configuration with the given fields replaced.
  CoreSettingsConfig copyWith({
    String? environment,
    String? apiBaseUrl,
    int? defaultPageSize,
    Duration? requestTimeout,
    Map<String, Object?>? metadata,
  }) {
    return CoreSettingsConfig(
      environment: environment ?? this.environment,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      defaultPageSize: defaultPageSize ?? this.defaultPageSize,
      requestTimeout: requestTimeout ?? this.requestTimeout,
      metadata: metadata ?? this.metadata,
    );
  }
}

/// Shared common data payload built from [CoreSettingsConfig] and optional
/// per-call overrides for consumption by other packages.
class SharedAppData {
  /// Creates a [SharedAppData] payload.
  const SharedAppData({
    required this.environment,
    required this.pageSize,
    required this.attributes,
  });

  /// Active environment name.
  final String environment;

  /// Resolved page size for the consuming operation.
  final int pageSize;

  /// Merged key-value attributes available to consuming packages.
  final Map<String, Object?> attributes;
}

/// Core settings and shared data builder service for workspace packages.
@lazySingleton
class CoreSettingsService {
  /// Creates a [CoreSettingsService] backed by [EnvConfig].
  CoreSettingsService(EnvConfig envConfig)
    : _envConfig = envConfig,
      config = CoreSettingsConfig(
        environment: envConfig.flavor,
        apiBaseUrl: envConfig.apiBaseUrl,
        requestTimeout: envConfig.apiTimeout,
      );

  final EnvConfig _envConfig;

  /// Current active [CoreSettingsConfig].
  CoreSettingsConfig config;

  /// Whether the app is running in production flavor.
  bool get isProduction => _envConfig.isProd;

  /// Reads a typed setting value from [CoreSettingsConfig.metadata].
  T? readSetting<T>(String key) {
    final value = config.metadata[key];
    return value is T ? value : null;
  }

  /// Builds a [SharedAppData] object combining global core settings with
  /// optional [overrides] provided by a consuming package.
  SharedAppData buildSharedData({
    int? pageSize,
    Map<String, Object?> overrides = const <String, Object?>{},
  }) {
    final mergedAttributes = Map<String, Object?>.unmodifiable(
      <String, Object?>{
        ...config.metadata,
        ...overrides,
      },
    );
    return SharedAppData(
      environment: config.environment,
      pageSize: pageSize ?? config.defaultPageSize,
      attributes: mergedAttributes,
    );
  }

  /// Builds a [SharedAppData] payload enriched with [company] and its default
  /// currency metadata when available.
  SharedAppData buildSharedDataForCompany(
    Company? company, {
    int? pageSize,
    Map<String, Object?> overrides = const <String, Object?>{},
  }) {
    final defaultCurrency = company?.defaultCurrency;
    return buildSharedData(
      pageSize: pageSize,
      overrides: <String, Object?>{
        if (company != null) ...<String, Object?>{
          'companyId': company.id,
          'companyName': company.name,
          if (company.code != null) 'companyCode': company.code,
        },
        if (defaultCurrency != null) ...<String, Object?>{
          'currencyCode': defaultCurrency.code,
          'currencySymbol': defaultCurrency.symbol,
          'exchangeRate': defaultCurrency.exchangeRate,
        },
        ...overrides,
      },
    );
  }
}
