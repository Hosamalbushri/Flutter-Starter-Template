import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import 'core_settings_state.dart';

/// Manages the [CoreSettingsState] for the core_settings screen.
///
/// Public methods return `void`; new state flows out only through `emit`.
@injectable
class CoreSettingsCubit extends Cubit<CoreSettingsState> {
  CoreSettingsCubit() : super(const CoreSettingsState());

  /// Loads the screen's initial data.
  void load() => emit(state.copyWith(isReady: true));
}
