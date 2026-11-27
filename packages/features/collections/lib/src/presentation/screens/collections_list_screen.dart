import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

import '../collections_routes.dart';
// fst:document:engine:start
import '../widgets/collections_import_sheet.dart';
// fst:document:engine:end
import '../widgets/collections_list_view.dart';

/// Standalone collections browser (reachable at `/collections`).
class CollectionsListScreen extends StatefulWidget {
  const CollectionsListScreen({super.key});

  @override
  State<CollectionsListScreen> createState() => _CollectionsListScreenState();
}

class _CollectionsListScreenState extends State<CollectionsListScreen> {
  var _contentGeneration = 0;

  Future<void> _createCollection() async {
    final changed = await context.push<bool>(CollectionsRoutes.create);
    if (changed == true && mounted) {
      setState(() => _contentGeneration++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: context.l10n.collectionsTitle,
      padding: EdgeInsets.zero,
      // fst:document:engine:start
      actions: [
        IconButton(
          icon: const Icon(Icons.file_upload_outlined),
          tooltip: context.l10n.collectionsImportAction,
          onPressed: () => CollectionsImportSheet.show(context),
        ),
      ],
      // fst:document:engine:end
      floatingActionButton: FloatingActionButton(
        heroTag: 'collections-add-fab',
        tooltip: context.l10n.collectionsCreate,
        onPressed: _createCollection,
        child: const FaIcon(FontAwesomeIcons.plus),
      ),
      body: CollectionsListView(
        key: ValueKey('collections-list-$_contentGeneration'),
      ),
    );
  }
}
