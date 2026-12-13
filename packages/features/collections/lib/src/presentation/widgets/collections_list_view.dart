import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../locator.dart';
import '../bloc/collections_list/collections_list_bloc.dart';
import '../bloc/collections_list/collections_list_state.dart';
import '../collections_routes.dart';
import 'collection_card.dart';

/// Self-contained collections grid: provides its own [CollectionsListBloc],
/// handles loading/error/empty states, and renders a responsive grid of
/// [CollectionCard]s. Reused by the standalone screen and the bookmarks
/// "Collections" tab.
class CollectionsListView extends StatelessWidget {
  const CollectionsListView({super.key, this.padding});

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<CollectionsListBloc>()
            ..add(const CollectionsListLoadRequested()),
      child: _CollectionsListBody(padding: padding),
    );
  }
}

class _CollectionsListBody extends StatelessWidget {
  const _CollectionsListBody({this.padding});

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CollectionsListBloc, CollectionsListState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.items != current.items ||
          previous.failure != current.failure,
      builder: (context, state) {
        if (state.isLoading && state.items.isEmpty) {
          return const AppSkeletonList(hasLeading: false);
        }
        if (state.failure != null && state.items.isEmpty) {
          return AppErrorView(
            message: context.l10n.collectionsLoadError,
            retryLabel: context.l10n.commonRetry,
            onRetry: () => context.read<CollectionsListBloc>().add(
              const CollectionsListLoadRequested(),
            ),
          );
        }
        if (state.items.isEmpty) {
          return AppEmptyView(
            icon: FontAwesomeIcons.layerGroup,
            title: context.l10n.collectionsEmptyTitle,
            message: context.l10n.collectionsEmptyMessage,
            action: AppButton(
              label: context.l10n.collectionsCreate,
              icon: FontAwesomeIcons.plus,
              onPressed: () => _createCollection(context),
            ),
          );
        }

        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1).clamp(1.0, 2.0);
        final mainAxisExtent = 116 * (1 + (textScale - 1) * 0.45);

        return GridView.builder(
          padding:
              padding ??
              const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                96,
              ),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: mainAxisExtent,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
          ),
          itemCount: state.items.length,
          itemBuilder: (context, index) {
            final collection = state.items[index];
            final summary = CollectionSummary(
              id: collection.id,
              name: collection.name,
              icon: collection.icon,
              color: collection.color,
              itemCount: collection.itemCount,
            );
            return CollectionCard(
              collection: summary,
              width: double.infinity,
              onTap: () => _openDetail(context, collection.id),
            ).animateStaggerItem(index);
          },
        );
      },
    );
  }

  Future<void> _createCollection(BuildContext context) async {
    final changed = await context.push<bool>(CollectionsRoutes.create);
    if (changed == true && context.mounted) {
      context.read<CollectionsListBloc>().add(
        const CollectionsListLoadRequested(),
      );
    }
  }

  Future<void> _openDetail(BuildContext context, String id) async {
    final changed = await context.push<bool>(CollectionsRoutes.detail(id));
    if (changed == true && context.mounted) {
      context.read<CollectionsListBloc>().add(
        const CollectionsListLoadRequested(),
      );
    }
  }
}
