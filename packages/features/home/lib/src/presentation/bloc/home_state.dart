import 'package:architecture/architecture.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:shared_contracts/shared_contracts.dart';

part 'home_state.freezed.dart';

@freezed
abstract class HomeState with _$HomeState {
  const factory HomeState({
    @Default(0) int totalItems,
    @Default(0) int recentItemsCount,
    @Default(0) int uniqueTags,
    @Default([]) List<DashboardItem> recentItems,
    @Default([]) List<DashboardCategory> categories,
    @Default(false) bool isLoading,
    Failure? failure,
  }) = _HomeState;
}
