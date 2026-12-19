import 'package:architecture/architecture.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_contracts/shared_contracts.dart';

import 'home_state.dart';

part 'home_event.dart';

@injectable
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc(this._dashboardReader) : super(const HomeState()) {
    on<HomeLoadRequested>(_onLoadRequested, transformer: droppable());
  }

  static const Duration refreshCooldown = Duration(seconds: 30);

  final DashboardDataReader _dashboardReader;
  DateTime? _lastLoadedAt;

  Future<void> _onLoadRequested(
    HomeLoadRequested event,
    Emitter<HomeState> emit,
  ) async {
    final now = DateTime.now();
    if (!event.force &&
        _lastLoadedAt != null &&
        now.difference(_lastLoadedAt!) < refreshCooldown) {
      return;
    }
    if (state.totalItems == 0 && state.categories.isEmpty) {
      emit(state.copyWith(isLoading: true, failure: null));
    }
    final result = await _dashboardReader();
    switch (result) {
      case Ok(value: final stats):
        _lastLoadedAt = DateTime.now();
        emit(
          state.copyWith(
            isLoading: false,
            failure: null,
            totalItems: stats.totalItems,
            recentItemsCount: stats.recentItemsCount,
            uniqueTags: stats.uniqueTags,
            recentItems: stats.recentItems,
            categories: stats.categories,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}
