import 'package:app_ui/app_ui.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import '../widgets/quick_count_bottom_sheet.dart';
import '../widgets/quick_count_grid_tile.dart';
import '../widgets/quick_count_spotlight_card.dart';
import '../widgets/stock_bottom_dock.dart';
import '../widgets/stock_count_scan_actions.dart';
import '../widgets/stock_unit_tier_selector.dart';

/// POS-inspired high-speed stock counting screen:
/// - Mobile: Thumb-zone sticky bottom bar + spotlight card + paginated 2-col grid.
/// - Tablet/Wide (>=720dp): 65/35 split-screen catalog grid + live spotlight panel.
class QuickStockCountScreen extends StatefulWidget {
  const QuickStockCountScreen({super.key});

  @override
  State<QuickStockCountScreen> createState() => _QuickStockCountScreenState();
}

class _QuickStockCountScreenState extends State<QuickStockCountScreen> {
  final _scrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();
  int _lastHandledEffectId = 0;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final state = context.read<StockCountDetailBloc>().state;
    if (state is! StockCountDetailLoaded ||
        !state.hasMore ||
        state.isLoadingMore) {
      return;
    }
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    if (maxScroll > 0 && _scrollCtrl.position.pixels >= maxScroll * 0.8) {
      context.read<StockCountDetailBloc>().add(
        const StockCountNextPageRequested(),
      );
    }
  }

  void _adjustItem(
    BuildContext context,
    StockCountItem item,
    StockCountUnitLevel unit,
    int delta,
  ) {
    final next = item.countedBreakdown.addToLevel(
      delta,
      unit,
      subFactor: item.subUnitFactor,
      analyticalFactor: item.analyticalUnitFactor,
    );
    context.read<StockCountDetailBloc>().add(
      StockCountItemQtyUpdated(
        itemId: item.id,
        mainQty: next.main,
        subQty: next.sub,
        analyticalQty: next.analytical,
      ),
    );
  }

  Future<void> _openQuickEdit(
    BuildContext context,
    StockCountItem item,
    StockCountUnitLevel activeUnit,
  ) async {
    final result = await QuickCountBottomSheet.show(
      context,
      item: item,
      activeUnit: activeUnit,
    );
    if (result != null && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        StockCountItemQtyUpdated(
          itemId: item.id,
          mainQty: result.main,
          subQty: result.sub,
          analyticalQty: result.analytical,
          notes: result.notes,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<StockCountDetailBloc, StockCountDetailState>(
      listenWhen: (prev, curr) {
        if (ModalRoute.of(context)?.isCurrent != true) return false;
        if (curr is! StockCountDetailLoaded || curr.effect == null) return false;
        return curr.effect!.id != _lastHandledEffectId;
      },
      listener: (context, state) {
        if (state is! StockCountDetailLoaded || state.effect == null) return;
        final effect = state.effect!;
        _lastHandledEffectId = effect.id;

        switch (effect) {
          case StockCountFinalizedEffect():
            Navigator.of(context).pop();
          case StockCountUnknownBarcodeEffect(:final barcode):
            AppSnackbar.show(
              context,
              message: l10n.stockCountBarcodeUnknown(barcode),
              variant: AppSnackbarVariant.warning,
            );
            context.read<StockCountDetailBloc>().add(
              const StockCountUnknownBarcodeDismissed(),
            );
          case StockCountBatchAppliedEffect(:final count):
            AppSnackbar.show(
              context,
              message: l10n.stockCountBatchApplied(count),
              variant: AppSnackbarVariant.success,
            );
          case StockCountBarcodeLinkedEffect(:final itemName):
            AppSnackbar.show(
              context,
              message: l10n.stockCountBarcodeLinked(itemName),
              variant: AppSnackbarVariant.success,
            );
          case StockCountUndoAvailableEffect(:final itemName):
            AppSnackbar.show(
              context,
              message: l10n.stockCountUndoMatch(itemName),
              duration: const Duration(seconds: 5),
              actionLabel: l10n.commonUndo,
              onAction: () => context.read<StockCountDetailBloc>().add(
                const StockCountLastActionUndone(),
              ),
            );
          case StockCountExportReadyEffect():
            break;
          case StockCountDetailErrorEffect(:final message):
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
        }
      },
      builder: (context, state) {
        if (state is! StockCountDetailLoaded) {
          return AppScaffold(
            title: l10n.stockCountQuickMode,
            padding: EdgeInsets.zero,
            body: const AppSkeletonList(hasLeading: false),
          );
        }

        if (_searchCtrl.text != state.searchQuery) {
          _searchCtrl.value = TextEditingValue(
            text: state.searchQuery,
            selection: TextSelection.collapsed(offset: state.searchQuery.length),
          );
        }

        final spotlightItem =
            state.spotlightItem ??
            (state.lastScannedItemId != null
                ? state.items
                      .where((i) => i.id == state.lastScannedItemId)
                      .firstOrNull
                : null);

        return AppScaffold(
          title: l10n.stockCountQuickMode,
          padding: EdgeInsets.zero,
          actions: [
            IconButton(
              icon: Icon(
                state.inlineScannerOpen
                    ? Icons.videocam_off_outlined
                    : Icons.qr_code_scanner_rounded,
              ),
              tooltip: l10n.stockCountInlineScanner,
              onPressed: () => context.read<StockCountDetailBloc>().add(
                const StockCountInlineScannerToggled(),
              ),
            ),
          ],
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 720;
              if (isWide) {
                return Row(
                  children: [
                    Expanded(
                      flex: 65,
                      child: _buildCatalogColumn(
                        context,
                        state,
                        crossAxisCount: constraints.maxWidth >= 1024 ? 3 : 2,
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      color: Theme.of(
                        context,
                      ).colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                    Expanded(
                      flex: 35,
                      child: _buildWideSidePanel(
                        context,
                        state,
                        spotlightItem,
                      ),
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(
                    child: _buildCatalogColumn(
                      context,
                      state,
                      crossAxisCount: 2,
                      spotlightItem: spotlightItem,
                    ),
                  ),
                  _buildBottomActionBar(context, state.session),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildCatalogColumn(
    BuildContext context,
    StockCountDetailLoaded state, {
    required int crossAxisCount,
    StockCountItem? spotlightItem,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        AnimatedSize(
          duration: AppDurations.fast,
          child: state.inlineScannerOpen
              ? SizedBox(
                  height: 170,
                  child: AppBarcodeScannerView(
                    config: const BarcodeScanConfig(
                      autoCloseOnDetect: false,
                      enableZoom: false,
                      allowGalleryPick: false,
                    ),
                    onDetect: (result) {
                      HapticFeedback.mediumImpact();
                      context.read<StockCountDetailBloc>().add(
                        StockCountBarcodeScanned(result.rawValue),
                      );
                    },
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hint: l10n.stockCountSearchHint,
                      onChanged: (v) => context
                          .read<StockCountDetailBloc>()
                          .add(StockCountSearchChanged(v)),
                      onClear: () {
                        _searchCtrl.clear();
                        context.read<StockCountDetailBloc>().add(
                          const StockCountSearchChanged(''),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton.filled(
                      onPressed: () =>
                          StockCountScanActions.openSingleScan(context),
                      tooltip: l10n.stockCountScanSingle,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              StockUnitTierSelector(
                activeUnit: state.activeUnit,
                onChanged: (unit) => context.read<StockCountDetailBloc>().add(
                  StockCountActiveUnitChanged(unit),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.stockCountTapToCountHint,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (spotlightItem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: QuickCountSpotlightCard(
              item: spotlightItem,
              activeUnit: state.activeUnit,
              onAdjust: (delta) =>
                  _adjustItem(context, spotlightItem, state.activeUnit, delta),
              onMatchExpected: () => context.read<StockCountDetailBloc>().add(
                StockCountItemMatchedExpected(spotlightItem.id),
              ),
              onEdit: () =>
                  _openQuickEdit(context, spotlightItem, state.activeUnit),
            ),
          ),
        Expanded(
          child: state.items.isEmpty
              ? AppEmptyView(
                  icon: FontAwesomeIcons.boxOpen,
                  title: l10n.stockCountEmptyItems,
                  message: l10n.stockCountEmptySessionsHint,
                )
              : GridView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 1.48,
                  ),
                  itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= state.items.length) {
                      return const Center(child: AppLoading());
                    }
                    final item = state.items[index];
                    return QuickCountGridTile(
                      key: ValueKey(item.id),
                      item: item,
                      isHighlighted: item.id == state.lastScannedItemId,
                      onTapIncrement: () =>
                          _adjustItem(context, item, state.activeUnit, 1),
                      onEdit: () =>
                          _openQuickEdit(context, item, state.activeUnit),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildWideSidePanel(
    BuildContext context,
    StockCountDetailLoaded state,
    StockCountItem? spotlightItem,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = state.session;
    final total = session.totalItems;
    final counted = session.countedItems;
    final pct = total == 0 ? 0 : ((counted / total) * 100).round();

    return Container(
      color: scheme.surfaceContainerLowest,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.stockCountProgressLabel}: $pct% ($counted/$total)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : (counted / total).clamp(0.0, 1.0),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${l10n.stockCountMatchedLabel}: ${session.matchedItems}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: context.semanticColors.success,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${l10n.stockCountDiscrepancyLabel}: ${session.discrepancyItems}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.error,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (spotlightItem != null)
            QuickCountSpotlightCard(
              item: spotlightItem,
              activeUnit: state.activeUnit,
              onAdjust: (delta) =>
                  _adjustItem(context, spotlightItem, state.activeUnit, delta),
              onMatchExpected: () => context.read<StockCountDetailBloc>().add(
                StockCountItemMatchedExpected(spotlightItem.id),
              ),
              onEdit: () =>
                  _openQuickEdit(context, spotlightItem, state.activeUnit),
            ),
          const Spacer(),
          AppButton(
            label: l10n.stockCountScanBatch,
            icon: FontAwesomeIcons.qrcode,
            size: AppButtonSize.large,
            expand: true,
            onPressed: () => StockCountScanActions.openBatchScan(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: l10n.stockCountFinalize,
            icon: FontAwesomeIcons.circleCheck,
            variant: AppButtonVariant.tonal,
            size: AppButtonSize.large,
            expand: true,
            onPressed: () => _confirmFinalize(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(
    BuildContext context,
    StockCountSession session,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = session.totalItems;
    final counted = session.countedItems;
    final pct = total == 0 ? 0 : ((counted / total) * 100).round();

    return StockBottomDock(
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pct% · $counted/$total',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '${l10n.stockCountDiscrepancyLabel}: ${session.discrepancyItems}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: session.discrepancyItems > 0
                      ? scheme.error
                      : context.semanticColors.success,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppButton(
              label: l10n.stockCountScanBatch,
              icon: FontAwesomeIcons.qrcode,
              size: AppButtonSize.medium,
              expand: true,
              onPressed: () => StockCountScanActions.openBatchScan(context),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: 48,
            height: 48,
            child: IconButton.filledTonal(
              tooltip: l10n.stockCountFinalize,
              onPressed: () => _confirmFinalize(context),
              icon: const Icon(Icons.check_circle_outline),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmFinalize(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await AppConfirmDialog.show(
      context,
      title: l10n.stockCountFinalize,
      message: l10n.stockCountFinalizeConfirm,
      confirmLabel: l10n.stockCountFinalize,
      cancelLabel: l10n.commonCancel,
    );
    if (ok && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        const StockCountSessionFinalized(),
      );
    }
  }
}
