import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../locator.dart';
import '../bloc/home_bloc.dart';
import '../widgets/home_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeBloc _bloc;
  StreamSubscription<void>? _activitySubscription;
  StreamSubscription<AppShellTab>? _tabSubscription;

  @override
  void initState() {
    super.initState();
    _bloc = getIt<HomeBloc>()..add(const HomeLoadRequested());
    if (getIt.isRegistered<ActivityNotifier>()) {
      _activitySubscription = getIt<ActivityNotifier>().onActivityOccurred
          .listen((_) {
            if (!_bloc.isClosed) {
              _bloc.add(const HomeLoadRequested(force: true));
            }
          });
    }
    _tabSubscription = AppTabRefreshScope.maybeOf(context)?.listen((tab) {
      if (tab == AppShellTab.home && !_bloc.isClosed) {
        _bloc.add(const HomeLoadRequested());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_tabSubscription?.cancel());
    unawaited(_activitySubscription?.cancel());
    unawaited(_bloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: const HomeBody(),
    );
  }
}
