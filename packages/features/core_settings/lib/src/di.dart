import 'package:injectable/injectable.dart';

/// Code-generation anchor for the feature_core_settings micro-package.
///
/// Running `build_runner` here generates `di.module.dart` containing
/// `FeatureCoreSettingsPackageModule`, which the host app wires via
/// `externalPackageModulesBefore`.
@InjectableInit.microPackage()
void initCoreSettingsFeature() {}
