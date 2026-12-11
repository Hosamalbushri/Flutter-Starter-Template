import 'package:app_ui/app_ui.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../domain/repositories/stock_count_repository.dart';
import '../../domain/services/stock_count_import_delegate.dart';
import '../../domain/services/stock_count_streaming_persistence_adapter.dart';
import '../../locator.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import '../widgets/quick_count_bottom_sheet.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_count_item_tile.dart';
import '../widgets/stock_count_scan_actions.dart';
import '../widgets/stock_count_summary_header.dart';
import '../widgets/stock_unit_tier_selector.dart';
import 'quick_stock_count_screen.dart';

class StockCountSessionScreen extends StatelessWidget {
  const StockCountSessionScreen({
    super.key,
    required this.sessionId,
    this.embeddedMode = false,
    this.onSessionMutated,
  });

  final String sessionId;
  final bool embeddedMode;
  final VoidCallback? onSessionMutated;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<StockCountDetailBloc>()
            ..add(StockCountDetailLoadRequested(sessionId)),
      child: _StockCountSessionView(
        sessionId: sessionId,
        embeddedMode: embeddedMode,
        onSessionMutated: onSessionMutated,
      ),
    );
  }
}

class _StockCountSessionView extends StatefulWidget {
  const _StockCountSessionView({
    required this.sessionId,
    required this.embeddedMode,
    this.onSessionMutated,
  });

  final String sessionId;
  final bool embeddedMode;
  final VoidCallback? onSessionMutated;

  @override
  State<_StockCountSessionView> createState() => _StockCountSessionViewState();
}

class _StockCountSessionViewState extends State<_StockCountSessionView> {
  int _lastHandledEffectId = 0;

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
          case StockCountUnknownBarcodeEffect(:final barcode):
            _showUnknownBarcodeSheet(context, state, barcode);
          case StockCountBatchAppliedEffect(:final count):
            widget.onSessionMutated?.call();
            AppSnackbar.show(
              context,
              message: l10n.stockCountBatchApplied(count),
              variant: AppSnackbarVariant.success,
            );
          case StockCountBarcodeLinkedEffect(:final itemName):
            widget.onSessionMutated?.call();
            AppSnackbar.show(
              context,
              message: l10n.stockCountBarcodeLinked(itemName),
              variant: AppSnackbarVariant.success,
            );
          case StockCountUndoAvailableEffect(:final itemName):
            widget.onSessionMutated?.call();
            AppSnackbar.show(
              context,
              message: l10n.stockCountUndoMatch(itemName),
              duration: const Duration(seconds: 5),
              actionLabel: l10n.commonUndo,
              onAction: () {
                context.read<StockCountDetailBloc>().add(
                  const StockCountLastActionUndone(),
                );
              },
            );
          case StockCountFinalizedEffect():
            widget.onSessionMutated?.call();
            AppSnackbar.show(
              context,
              message: l10n.stockCountStatusCompleted,
              variant: AppSnackbarVariant.success,
            );
          case StockCountExportReadyEffect(:final session, :final items):
            StockCountExportHelper.openPreview(
              context,
              session: session,
              items: items,
            );
          case StockCountDetailErrorEffect(:final message):
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
        }
      },
      builder: (context, state) {
        switch (state) {
          case StockCountDetailInitial():
          case StockCountDetailLoading():
            return AppScaffold(
              title: l10n.stockCountTitle,
              leading: widget.embeddedMode ? const SizedBox.shrink() : null,
              padding: EdgeInsets.zero,
              body: const AppSkeletonList(hasLeading: false),
            );
          case StockCountDetailFailure(:final message):
            return AppScaffold(
              title: l10n.stockCountTitle,
              leading: widget.embeddedMode ? const SizedBox.shrink() : null,
              body: AppErrorView(
                title: l10n.stockCountTitle,
                message: message,
                retryLabel: l10n.commonRetry,
                onRetry: () => context.read<StockCountDetailBloc>().add(
                  StockCountDetailLoadRequested(widget.sessionId),
                ),
              ),
            );
          case StockCountDetailLoaded():
            return _LoadedScaffold(
              session: state.session,
              items: state.items,
              searchQuery: state.searchQuery,
              filter: state.filter,
              activeUnit: state.activeUnit,
              inlineScannerOpen: state.inlineScannerOpen,
              hasMore: state.hasMore,
              isLoadingMore: state.isLoadingMore,
              lastScannedItemId: state.lastScannedItemId,
              pendingItemIds: state.pendingItemIds,
              embeddedMode: widget.embeddedMode,
              onAddItem: () => _showAddItemSheet(context),
              onImport: () => _openImport(context, state.session.id),
              onSingleScan: () => StockCountScanActions.openSingleScan(context),
              onBatchScan: () => StockCountScanActions.openBatchScan(context),
              onSessionMutated: widget.onSessionMutated,
            );
        }
      },
    );
  }

  Future<void> _showUnknownBarcodeSheet(
    BuildContext context,
    StockCountDetailLoaded state,
    String barcode,
  ) async {
    final l10n = context.l10n;
    final bloc = context.read<StockCountDetailBloc>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.stockCountUnknownBarcodeTitle,
              style: Theme.of(sheetCtx).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.stockCountBarcodeUnknown(barcode),
              style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.stockCountUnknownQuickAdd,
              icon: FontAwesomeIcons.plus,
              onPressed: () => Navigator.of(sheetCtx).pop('add'),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: l10n.stockCountUnknownSearchLink,
              icon: FontAwesomeIcons.link,
              variant: AppButtonVariant.outlined,
              onPressed: () => Navigator.of(sheetCtx).pop('link'),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: l10n.stockCountUnknownSkip,
              variant: AppButtonVariant.text,
              onPressed: () => Navigator.of(sheetCtx).pop('skip'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'add') {
      await _showAddItemSheet(context, initialBarcode: barcode);
    } else if (choice == 'link') {
      await _showLinkExistingSheet(context, state.items, barcode);
    } else {
      bloc.add(const StockCountUnknownBarcodeDismissed());
    }
  }

  Future<void> _showLinkExistingSheet(
    BuildContext context,
    List<StockCountItem> items,
    String barcode,
  ) async {
    final l10n = context.l10n;
    final bloc = context.read<StockCountDetailBloc>();
    final selected = await showModalBottomSheet<StockCountItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => _LinkBarcodeBottomSheet(
        items: items,
        barcode: barcode,
        title: l10n.stockCountUnknownSearchLink,
        searchHint: l10n.stockCountSearchHint,
      ),
    );
    if (selected != null && context.mounted) {
      bloc.add(
        StockCountBarcodeLinkedToItem(itemId: selected.id, barcode: barcode),
      );
    }
  }

  Future<void> _openImport(BuildContext context, String sessionId) async {
    final delegate = getIt<StockCountImportDelegate>()
      ..targetSessionId = sessionId;
    final registry = DocumentFormatRegistry.standard();
    await UnifiedImportHelper.openImport(
      context,
      config: UnifiedImportConfig(
        title: context.l10n.stockCountImportItems,
        importDefinition: delegate.importDefinition,
        showQuotaBanner: false,
        onCommitImport:
            ({
              required bytes,
              required filePath,
              required format,
              required duplicatePolicy,
              required cancellationToken,
              required onProgress,
            }) async {
              final streamingAdapter = registry.getStreamingImportAdapter(
                format,
              );
              if (filePath != null &&
                  filePath.isNotEmpty &&
                  streamingAdapter.isFullyStreaming) {
                final persistence = StockCountStreamingPersistenceAdapter(
                  repository: getIt<StockCountRepository>(),
                  sessionId: sessionId,
                  duplicatePolicy: duplicatePolicy,
                );
                final tracker = await FileStreamingDuplicateTracker.create();
                try {
                  final result = await const StreamingImportPipeline().execute(
                    source: FileStreamingImportSource(filePath),
                    adapter: streamingAdapter,
                    definition: delegate.importDefinition,
                    duplicateTracker: tracker,
                    persistence: persistence,
                    cancellationToken: cancellationToken,
                    onProgress: onProgress,
                  );
                  return ImportResultReport(
                    totalRead: result.totalRows,
                    validCount: result.validCount,
                    invalidCount: result.invalidCount,
                    duplicateCount: result.duplicateCount,
                    importedCount: result.persistedCount,
                    failedCount: 0,
                  );
                } finally {
                  tracker.close();
                }
              }
              final adapter = registry.getImportAdapter(format);
              final plan = await adapter.preparePlan(
                bytes ?? const <int>[],
                delegate.importDefinition,
                cancellationToken: cancellationToken,
                onProgress: onProgress,
              );
              return delegate.executeImport(
                validRows: plan.validRows,
                duplicatePolicy: duplicatePolicy,
                cancellationToken: cancellationToken,
              );
            },
        onImportCompleted: () {
          if (context.mounted) {
            widget.onSessionMutated?.call();
            context.read<StockCountDetailBloc>().add(
              StockCountDetailLoadRequested(sessionId),
            );
          }
        },
      ),
    );
  }

  Future<void> _showAddItemSheet(
    BuildContext context, {
    String initialBarcode = '',
  }) async {
    final input = await showModalBottomSheet<StockCountItemInput>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddItemBottomSheet(
        sessionId: widget.sessionId,
        initialBarcode: initialBarcode,
      ),
    );

    if (input != null && context.mounted) {
      context.read<StockCountDetailBloc>().add(StockCountItemAdded(input));
    }
  }
}

class _LoadedScaffold extends StatefulWidget {
  const _LoadedScaffold({
    required this.session,
    required this.items,
    required this.searchQuery,
    required this.filter,
    required this.activeUnit,
    required this.inlineScannerOpen,
    required this.hasMore,
    required this.isLoadingMore,
    required this.lastScannedItemId,
    required this.pendingItemIds,
    required this.embeddedMode,
    required this.onAddItem,
    required this.onImport,
    required this.onSingleScan,
    required this.onBatchScan,
    this.onSessionMutated,
  });

  final StockCountSession session;
  final List<StockCountItem> items;
  final String searchQuery;
  final StockCountFilter filter;
  final StockCountUnitLevel activeUnit;
  final bool inlineScannerOpen;
  final bool hasMore;
  final bool isLoadingMore;
  final String? lastScannedItemId;
  final Set<String> pendingItemIds;
  final bool embeddedMode;
  final VoidCallback onAddItem;
  final VoidCallback onImport;
  final VoidCallback onSingleScan;
  final VoidCallback onBatchScan;
  final VoidCallback? onSessionMutated;

  @override
  State<_LoadedScaffold> createState() => _LoadedScaffoldState();
}

class _LoadedScaffoldState extends State<_LoadedScaffold> {
  final _scrollCtrl = ScrollController();
  late final TextEditingController _searchCtrl;
  bool _showJumpPill = false;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.searchQuery);
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _LoadedScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _searchCtrl.text) {
      _searchCtrl.value = TextEditingValue(
        text: widget.searchQuery,
        selection: TextSelection.collapsed(offset: widget.searchQuery.length),
      );
    }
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
    final shouldShowJump = _scrollCtrl.position.pixels > 160;
    if (shouldShowJump != _showJumpPill) {
      setState(() => _showJumpPill = shouldShowJump);
    }
    if (!widget.hasMore || widget.isLoadingMore) return;
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    if (maxScroll > 0 && _scrollCtrl.position.pixels >= maxScroll * 0.8) {
      context.read<StockCountDetailBloc>().add(
        const StockCountNextPageRequested(),
      );
    }
  }

  Future<void> _jumpToNextUncounted(BuildContext context) async {
    final nextUncounted = widget.items
        .where((i) => !i.isCounted)
        .firstOrNull;
    if (nextUncounted == null) return;
    await _openEditSheet(context, nextUncounted);
  }

  Future<void> _openEditSheet(
    BuildContext context,
    StockCountItem item,
  ) async {
    final result = await QuickCountBottomSheet.show(
      context,
      item: item,
      activeUnit: widget.activeUnit,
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

  Future<void> _confirmFinalize(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: l10n.stockCountFinalize,
      message: l10n.stockCountFinalizeConfirm,
      confirmLabel: l10n.stockCountFinalize,
      cancelLabel: l10n.commonCancel,
    );
    if (confirmed && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        const StockCountSessionFinalized(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final hasUncounted = widget.items.any((i) => !i.isCounted);

    return AppScaffold(
      title: widget.session.title,
      subtitle:
          '${widget.session.warehouseName} · ${widget.session.countedItems}/${widget.session.totalItems}',
      leading: widget.embeddedMode ? const SizedBox.shrink() : null,
      padding: EdgeInsets.zero,
      actions: [
        IconButton(
          tooltip: l10n.stockCountQuickMode,
          icon: const FaIcon(FontAwesomeIcons.bolt, size: AppIconSize.md),
          onPressed: () {
            final bloc = context.read<StockCountDetailBloc>();
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => BlocProvider.value(
                  value: bloc,
                  child: const QuickStockCountScreen(),
                ),
              ),
            );
          },
        ),
        PopupMenuButton<String>(
          icon: const FaIcon(
            FontAwesomeIcons.ellipsisVertical,
            size: AppIconSize.md,
          ),
          onSelected: (action) {
            switch (action) {
              case 'inline_scanner':
                context.read<StockCountDetailBloc>().add(
                  const StockCountInlineScannerToggled(),
                );
              case 'import':
                widget.onImport();
              case 'export':
                context.read<StockCountDetailBloc>().add(
                  const StockCountExportRequested(),
                );
              case 'finalize':
                _confirmFinalize(context);
            }
          },
          itemBuilder: (menuCtx) => [
            if (!widget.session.isCompleted)
              PopupMenuItem(
                value: 'inline_scanner',
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.camera,
                      size: AppIconSize.sm,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(l10n.stockCountInlineScanner),
                  ],
                ),
              ),
            if (!widget.session.isCompleted)
              PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.fileImport,
                      size: AppIconSize.sm,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(l10n.stockCountImportItems),
                  ],
                ),
              ),
            PopupMenuItem(
              value: 'export',
              child: Row(
                children: [
                  const FaIcon(
                    FontAwesomeIcons.print,
                    size: AppIconSize.sm,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(l10n.stockCountExportPdf),
                ],
              ),
            ),
            if (!widget.session.isCompleted)
              PopupMenuItem(
                value: 'finalize',
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.circleCheck,
                      size: AppIconSize.sm,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(l10n.stockCountFinalize),
                  ],
                ),
              ),
          ],
        ),
      ],
      floatingActionButton: widget.session.isCompleted
          ? null
          : _StockScanSpeedDialFab(
              showJumpUncounted: _showJumpPill && hasUncounted,
              onJumpUncounted: () => _jumpToNextUncounted(context),
              onSingleScan: widget.onSingleScan,
              onBatchScan: widget.onBatchScan,
              onAddItem: widget.onAddItem,
            ),
      body: Column(
        children: [
          StockCountSummaryHeader(
            session: widget.session,
            activeFilter: widget.filter,
            onFilterSelected: (filter) =>
                context.read<StockCountDetailBloc>().add(
                  StockCountFilterChanged(filter),
                ),
          ),
          if (!widget.session.isCompleted && widget.inlineScannerOpen)
            SizedBox(
              height: 180,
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
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Column(
              children: [
                AppSearchField(
                  controller: _searchCtrl,
                  hint: l10n.stockCountSearchHint,
                  onChanged: (value) =>
                      context.read<StockCountDetailBloc>().add(
                        StockCountSearchChanged(value),
                      ),
                  onClear: () {
                    _searchCtrl.clear();
                    context.read<StockCountDetailBloc>().add(
                      const StockCountSearchChanged(''),
                    );
                  },
                ),
                if (!widget.session.isCompleted) ...[
                  const SizedBox(height: AppSpacing.xs),
                  StockUnitTierSelector(
                    activeUnit: widget.activeUnit,
                    onChanged: (unit) =>
                        context.read<StockCountDetailBloc>().add(
                          StockCountActiveUnitChanged(unit),
                        ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: widget.items.isEmpty
                ? AppEmptyView(
                    icon: FontAwesomeIcons.barcode,
                    title: l10n.stockCountEmptyItems,
                    message: l10n.stockCountTapToCountHint,
                    action: widget.session.isCompleted
                        ? null
                        : AppButton(
                            label: l10n.stockCountImportItems,
                            onPressed: widget.onImport,
                          ),
                  )
                : AppSlidableAutoCloseGroup(
                    child: ListView.separated(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.xxxl,
                      ),
                      itemCount:
                          widget.items.length + (widget.isLoadingMore ? 1 : 0),
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        if (index >= widget.items.length) {
                          return const Padding(
                            padding: EdgeInsets.all(AppSpacing.md),
                            child: AppLoading(size: AppIconSize.lg),
                          );
                        }
                        final item = widget.items[index];
                        final isHighlighted =
                            item.id == widget.lastScannedItemId;
                        final isPending = widget.pendingItemIds.contains(
                          item.id,
                        );
                        return Opacity(
                          opacity: isPending ? 0.72 : 1.0,
                          child: AppSlidable(
                            groupTag: 'stock_items',
                            enabled: !widget.session.isCompleted,
                            startActions: [
                              AppSlidableAction.primary(
                                label: l10n.stockCountSwipeMatch,
                                icon: FontAwesomeIcons.check,
                                onPressed: (_) {
                                  context.read<StockCountDetailBloc>().add(
                                    StockCountItemMatchedExpected(item.id),
                                  );
                                },
                              ),
                            ],
                            endActions: [
                              AppSlidableAction.delete(
                                label: l10n.stockCountSwipeReset,
                                icon: FontAwesomeIcons.rotateLeft,
                                onPressed: (_) {
                                  context.read<StockCountDetailBloc>().add(
                                    StockCountItemResetToUncounted(item.id),
                                  );
                                },
                              ),
                            ],
                            child: StockCountItemTile(
                              item: item,
                              isReadOnly: widget.session.isCompleted,
                              isHighlighted: isHighlighted,
                              onIncrement: () {
                                final next = item.countedBreakdown.addToLevel(
                                  1,
                                  widget.activeUnit,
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
                              },
                              onDecrement: () {
                                final next = item.countedBreakdown.addToLevel(
                                  -1,
                                  widget.activeUnit,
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
                              },
                              onMatchExpected: () {
                                context.read<StockCountDetailBloc>().add(
                                  StockCountItemMatchedExpected(item.id),
                                );
                              },
                              onEdit: () => _openEditSheet(context, item),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          if (widget.session.isCompleted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              color: scheme.surfaceContainerHigh,
              child: Text(
                l10n.stockCountSessionLockedHint,
                textAlign: TextAlign.center,
                style: context.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StockScanSpeedDialFab extends StatefulWidget {
  const _StockScanSpeedDialFab({
    required this.showJumpUncounted,
    required this.onJumpUncounted,
    required this.onSingleScan,
    required this.onBatchScan,
    required this.onAddItem,
  });

  final bool showJumpUncounted;
  final VoidCallback onJumpUncounted;
  final VoidCallback onSingleScan;
  final VoidCallback onBatchScan;
  final VoidCallback onAddItem;

  @override
  State<_StockScanSpeedDialFab> createState() => _StockScanSpeedDialFabState();
}

class _StockScanSpeedDialFabState extends State<_StockScanSpeedDialFab> {
  bool _open = false;

  void _trigger(VoidCallback action) {
    setState(() => _open = false);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_open) ...[
          _SpeedDialItem(
            label: l10n.stockCountAddItem,
            icon: FontAwesomeIcons.plus,
            onPressed: () => _trigger(widget.onAddItem),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SpeedDialItem(
            label: l10n.stockCountScanBatch,
            icon: FontAwesomeIcons.layerGroup,
            onPressed: () => _trigger(widget.onBatchScan),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SpeedDialItem(
            label: l10n.stockCountScanSingle,
            icon: FontAwesomeIcons.barcode,
            isPrimary: true,
            onPressed: () => _trigger(widget.onSingleScan),
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (widget.showJumpUncounted) ...[
          FloatingActionButton.small(
            heroTag: 'stock_jump_uncounted',
            tooltip: l10n.stockCountJumpUncounted,
            backgroundColor: scheme.secondaryContainer,
            foregroundColor: scheme.onSecondaryContainer,
            onPressed: widget.onJumpUncounted,
            child: const FaIcon(
              FontAwesomeIcons.forwardStep,
              size: AppIconSize.sm,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        FloatingActionButton(
          heroTag: 'stock_scan_speed_dial',
          tooltip: l10n.stockCountScanSingle,
          onPressed: () {
            HapticFeedback.selectionClick();
            setState(() => _open = !_open);
          },
          child: AnimatedSwitcher(
            duration: AppDurations.fast,
            child: FaIcon(
              _open ? FontAwesomeIcons.xmark : FontAwesomeIcons.barcode,
              key: ValueKey(_open),
              size: AppIconSize.md,
            ),
          ),
        ),
      ],
    );
  }
}

class _SpeedDialItem extends StatelessWidget {
  const _SpeedDialItem({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isPrimary = false,
  });

  final String label;
  final FaIconData icon;
  final VoidCallback onPressed;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return FloatingActionButton.extended(
      heroTag: 'speed_dial_$label',
      onPressed: onPressed,
      backgroundColor: isPrimary
          ? scheme.primaryContainer
          : scheme.surfaceContainerHigh,
      foregroundColor: isPrimary
          ? scheme.onPrimaryContainer
          : scheme.onSurface,
      icon: FaIcon(icon, size: AppIconSize.sm),
      label: Text(label),
    );
  }
}

class _LinkBarcodeBottomSheet extends StatefulWidget {
  const _LinkBarcodeBottomSheet({
    required this.items,
    required this.barcode,
    required this.title,
    required this.searchHint,
  });

  final List<StockCountItem> items;
  final String barcode;
  final String title;
  final String searchHint;

  @override
  State<_LinkBarcodeBottomSheet> createState() =>
      _LinkBarcodeBottomSheetState();
}

class _LinkBarcodeBottomSheetState extends State<_LinkBarcodeBottomSheet> {
  final _ctrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = widget.items
        .where((item) {
          if (q.isEmpty) return true;
          return item.name.toLowerCase().contains(q) ||
              item.sku.toLowerCase().contains(q) ||
              item.barcode.toLowerCase().contains(q);
        })
        .toList(growable: false);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: context.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              widget.barcode,
              style: context.textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                color: context.colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppSearchField(
              controller: _ctrl,
              hint: widget.searchHint,
              onChanged: (v) => setState(() => _query = v),
              onClear: () {
                _ctrl.clear();
                setState(() => _query = '');
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  return ListTile(
                    title: Text(item.name),
                    subtitle: Text('${item.sku} · ${item.barcode}'),
                    trailing: const FaIcon(
                      FontAwesomeIcons.link,
                      size: AppIconSize.sm,
                    ),
                    onTap: () => Navigator.of(context).pop(item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddItemBottomSheet extends StatefulWidget {
  const _AddItemBottomSheet({
    required this.sessionId,
    this.initialBarcode = '',
  });

  final String sessionId;
  final String initialBarcode;

  @override
  State<_AddItemBottomSheet> createState() => _AddItemBottomSheetState();
}

class _AddItemBottomSheetState extends State<_AddItemBottomSheet> {
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  late final TextEditingController _barcodeCtrl;
  final _expectedCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    _barcodeCtrl = TextEditingController(text: widget.initialBarcode);
    _skuCtrl.text = widget.initialBarcode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _expectedCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final barcode = _barcodeCtrl.text.trim();
    if (name.isEmpty || (sku.isEmpty && barcode.isEmpty)) return;
    final expected = int.tryParse(_expectedCtrl.text.trim()) ?? 0;
    Navigator.of(context).pop(
      StockCountItemInput(
        sessionId: widget.sessionId,
        sku: sku.isEmpty ? barcode : sku,
        barcode: barcode.isEmpty ? sku : barcode,
        name: name,
        expectedMainQty: expected < 0 ? 0 : expected,
        countedMainQty: widget.initialBarcode.isNotEmpty ? 1 : 0,
        isCounted: widget.initialBarcode.isNotEmpty,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.stockCountAddItem, style: context.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _nameCtrl,
            label: l10n.stockCountItemName,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _skuCtrl,
            label: l10n.stockCountItemSku,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _barcodeCtrl,
            label: l10n.stockCountItemBarcode,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _expectedCtrl,
            label: l10n.stockCountExpectedQty,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: l10n.commonCancel,
                  variant: AppButtonVariant.outlined,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  label: l10n.stockCountAddItem,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
