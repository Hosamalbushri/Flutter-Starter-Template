import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';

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
        QuotaActionGate(
          quotaKey: QuotaKey.collections,
          limitReachedTitle: context.l10n.activationUsageLimits,
          limitReachedMessage: context.l10n.activationQuotaExceeded(
            EntitlementsScope.maybeOf(
                  context,
                )?.quotaFor(QuotaKey.collections).limit ??
                0,
          ),
          upgradeLabel: context.l10n.activationUpgradeButton,
          cancelLabel: context.l10n.commonCancel,
          onUpgradeTap: () => context.push<void>('/activation'),
          onPressed: () => CollectionsImportSheet.show(context),
          builder: (context, gatedOnPressed) => IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: context.l10n.collectionsImportAction,
            onPressed: gatedOnPressed,
          ),
        ),
      ],
      // fst:document:engine:end
      floatingActionButton: QuotaActionGate(
        quotaKey: QuotaKey.collections,
        limitReachedTitle: context.l10n.activationUsageLimits,
        limitReachedMessage: context.l10n.activationQuotaExceeded(
          EntitlementsScope.maybeOf(
                context,
              )?.quotaFor(QuotaKey.collections).limit ??
              0,
        ),
        upgradeLabel: context.l10n.activationUpgradeButton,
        cancelLabel: context.l10n.commonCancel,
        onUpgradeTap: () => context.push<void>('/activation'),
        onPressed: _createCollection,
        builder: (context, gatedOnPressed) => FloatingActionButton(
          heroTag: 'collections-add-fab',
          tooltip: context.l10n.collectionsCreate,
          onPressed: gatedOnPressed,
          child: const FaIcon(FontAwesomeIcons.plus),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: QuotaUsageBanner(
              quotaKey: QuotaKey.collections,
              label: context.l10n.activationCollectionsQuota,
              unlimitedLabel: context.l10n.activationUnlimited,
              upgradeLabel: context.l10n.activationUpgradeButton,
              onUpgradeTap: () => context.push<void>('/activation'),
            ),
          ),
          Expanded(
            child: CollectionsListView(
              key: ValueKey('collections-list-$_contentGeneration'),
            ),
          ),
        ],
      ),
    );
  }
}
