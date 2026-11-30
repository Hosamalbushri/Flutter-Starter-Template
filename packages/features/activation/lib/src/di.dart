import 'package:injectable/injectable.dart';

/// Code-generation anchor for the feature_activation micro-package.
///
/// Running `build_runner` here generates `di.module.dart` containing
/// `FeatureActivationPackageModule`, which the host app wires via
/// `externalPackageModulesBefore`.
@InjectableInit.microPackage()
void initActivationFeature() {}
