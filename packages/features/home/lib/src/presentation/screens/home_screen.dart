import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';

import '../widgets/home_widgets.dart';

/// Composable Home screen that renders only the widgets injected by enabled
/// feature modules via [HomeWidgetEntry].
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.widgets = const []});

  final List<HomeWidgetEntry> widgets;

  @override
  Widget build(BuildContext context) {
    return HomeBody(widgets: widgets);
  }
}
