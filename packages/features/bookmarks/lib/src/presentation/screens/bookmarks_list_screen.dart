import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../locator.dart';
import '../bloc/bookmarks_list/bookmarks_list_bloc.dart';
import '../widgets/bookmarks_list_widgets.dart';

class BookmarksListScreen extends StatefulWidget {
  const BookmarksListScreen({super.key});

  @override
  State<BookmarksListScreen> createState() => _BookmarksListScreenState();
}

class _BookmarksListScreenState extends State<BookmarksListScreen> {
  late final BookmarksListBloc _bloc;
  StreamSubscription<void>? _activitySubscription;
  StreamSubscription<AppShellTab>? _tabSubscription;

  @override
  void initState() {
    super.initState();
    _bloc = getIt<BookmarksListBloc>()..add(const BookmarksListLoadRequested());
    if (getIt.isRegistered<ActivityNotifier>()) {
      _activitySubscription = getIt<ActivityNotifier>().onActivityOccurred
          .listen((_) {
            if (!_bloc.isClosed) {
              _bloc.add(const BookmarksListLoadRequested(force: true));
            }
          });
    }
    _tabSubscription = AppTabRefreshScope.maybeOf(context)?.listen((tab) {
      if (tab == AppShellTab.secondary && !_bloc.isClosed) {
        _bloc.add(const BookmarksListLoadRequested());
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
      child: const BookmarksListView(),
    );
  }
}
