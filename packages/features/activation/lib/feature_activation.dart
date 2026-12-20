/// Activation feature: plans, usage quotas, paid features, and license key
/// redemption.
library;

export 'src/di.module.dart' show FeatureActivationPackageModule;
export 'src/domain/entities/activation.dart';
export 'src/presentation/activation_routes.dart';
export 'src/presentation/live_entitlements_reader.dart'
    show LiveEntitlementsReader;
export 'src/presentation/screens/activation_screen.dart';
