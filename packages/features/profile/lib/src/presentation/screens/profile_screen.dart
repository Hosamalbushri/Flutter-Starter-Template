import 'dart:async';

import 'package:app_ui/app_ui.dart';
// fst:auth:start
// Deliberate cross-feature capability import: profile surfaces auth's
// delete-account flow. Single consumer, so it stays in auth rather than being
// promoted to `shared` (see the capability exception in CLAUDE.md).
import 'package:feature_auth/feature_auth.dart';
// fst:auth:end
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../locator.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/profile_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileBloc _profileBloc;
  StreamSubscription<AppShellTab>? _tabSubscription;

  @override
  void initState() {
    super.initState();
    _profileBloc = getIt<ProfileBloc>()..add(const ProfileLoaded());
    _tabSubscription = AppTabRefreshScope.maybeOf(context)?.listen((tab) {
      if (tab == AppShellTab.profile && !_profileBloc.isClosed) {
        _profileBloc.add(const ProfileLoaded());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_tabSubscription?.cancel());
    unawaited(_profileBloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ProfileBloc>.value(value: _profileBloc),
        // fst:auth:start
        BlocProvider<DeleteAccountCubit>(
          create: (_) => getIt<DeleteAccountCubit>(),
        ),
        // fst:auth:end
      ],
      child: const ProfileBody(),
    );
  }
}
