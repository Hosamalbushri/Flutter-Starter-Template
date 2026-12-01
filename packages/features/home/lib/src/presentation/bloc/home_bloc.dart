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

  final DashboardDataReader _dashboardReader;

  Future<void> _onLoadRequested(
    HomeLoadRequested event,
    Emitter<HomeState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, failure: null));
    final result = await _dashboardReader();
    switch (result) {
      case Ok(value: final stats):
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
