/// CoreSettings feature.
///
/// The host app wires `FeatureCoreSettingsPackageModule` via
/// `externalPackageModulesBefore` and mounts `coreSettingsRoutes` through its
/// `FeatureModule`. Internals stay private.
library;

export 'src/di.module.dart' show FeatureCoreSettingsPackageModule;
export 'src/domain/services/core_settings_sync_controller.dart';
export 'src/presentation/core_settings_routes.dart';
export 'src/presentation/screens/companies_screen.dart';
export 'src/presentation/screens/core_settings_screen.dart';
export 'src/presentation/screens/dynamic_package_settings_screen.dart';
