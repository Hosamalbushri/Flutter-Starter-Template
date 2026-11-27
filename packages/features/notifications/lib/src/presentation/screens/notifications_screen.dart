import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../locator.dart';
import '../bloc/notifications_bloc.dart';
import '../widgets/notifications_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      // AppShell owns the initial load and tab-refresh policy. Reusing the
      // singleton here must not enqueue a second request during route build.
      value: getIt<NotificationsBloc>(),
      child: const NotificationsView(),
    );
  }
}
