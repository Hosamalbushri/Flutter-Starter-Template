import 'dart:async';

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
import '../widgets/stock_search_filter_bar.dart';
import 'quick_stock_count_screen.dart';

enum _DetailPhase { loading, failure, loaded }

typedef _SessionScaffoldSlice = ({
  _DetailPhase phase,
  String? title,
  String warehouseName,
  int countedItems,
  int totalItems,
  bool isCompleted,
  bool isFinalizing,
});

typedef _SessionFilterBarSlice = ({
  String searchQuery,
  StockCountFilter filter,
  StockItemsSort sort,
  int totalItems,
  int countedItems,
  int surplusItems,
  int shortageItems,
  int discrepancyItems,
  int matchedItems,
  int totalMatching,
  int positiveExpectedItems,
  int zeroExpectedItems,
  int negativeExpectedItems,
});

typedef _SessionItemsSlice = ({
  List<StockCountItem> items,
  bool isLoadingMore,
  String? lastScannedItemId,
  Set<String> pendingItemIds,
  bool isCompleted,
  StockCountUnitLevel activeUnit,
  int totalItems,
});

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

class _SessionActionsScope extends InheritedWidget {
  const _SessionActionsScope({
    required this.sessionId,
    required this.embeddedMode,
    required this.showJumpNotifier,
    required this.onAddItem,
    required this.onImport,
    required this.onSingleScan,
    required this.onBatchScan,
    required this.onOpenEditSheet,
    required super.child,
  });

  final String sessionId;
  final bool embeddedMode;
  final ValueNotifier<bool> showJumpNotifier;
  final VoidCallback onAddItem;
  final VoidCallback onImport;
  final VoidCallback onSingleScan;
  final VoidCallback onBatchScan;
  final Future<void> Function(BuildContext context, StockCountItem item)
  onOpenEditSheet;

  static _SessionActionsScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SessionActionsScope>()!;

  @override
  bool updateShouldNotify(_SessionActionsScope oldWidget) =>
      sessionId != oldWidget.sessionId || embeddedMode != oldWidget.embeddedMode;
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
  final ValueNotifier<bool> _showJumpNotifier = ValueNotifier<bool>(false);
  int _lastHandledEffectId = 0;

  @override
  void dispose() {
    _showJumpNotifier.dispose();
    super.dispose();
  }

  Future<void> _openEditSheet(
    BuildContext context,
    StockCountItem item,
  ) async {
    final bloc = context.read<StockCountDetailBloc>();
    final state = bloc.state;
    final activeUnit = state is StockCountDetailLoaded
        ? state.activeUnit
        : StockCountUnitLevel.main;
    final result = await QuickCountBottomSheet.show(
      context,
      item: item,
      activeUnit: activeUnit,
    );
    if (result != null && context.mounted) {
      bloc.add(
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

  Future<void> _jumpToNextUncounted(BuildContext context) async {
    final bloc = context.read<StockCountDetailBloc>();
    if (bloc.state is! StockCountDetailLoaded) return;
    final nextUncounted = await bloc.findNextUncountedItem();
    if (nextUncounted == null || !context.mounted) return;
    await _openEditSheet(context, nextUncounted);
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

  Future<void> _showUnknownBarcodeSheet(
    BuildContext context,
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
      await _showLinkExistingSheet(context, barcode);
    } else {
      bloc.add(const StockCountUnknownBarcodeDismissed());
    }
  }

  Future<void> _showLinkExistingSheet(
    BuildContext context,
    String barcode,
  ) async {
    final l10n = context.l10n;
    final bloc = context.read<StockCountDetailBloc>();
    final selected = await showModalBottomSheet<StockCountItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => _LinkBarcodeBottomSheet(
        searchItems: bloc.searchItemsForLinking,
        barcode: barcode,
        title: l10n.stockCountUnknownSearchLink,
        searchHint: l10n.stockCountSearchHint,
        emptyTitle: l10n.stockCountNoMatchingResults,
        emptyHint: l10n.stockCountNoMatchingHint,
      ),
    );
    if (selected != null && context.mounted) {
      bloc.add(
        StockCountBarcodeLinkedToItem(itemId: selected.id, barcode: barcode),
      );
    }
  }

  Future<void> _openImport(BuildContext context) async {
    final sessionId = widget.sessionId;
    final delegate = getIt<StockCountImportDelegate>()
      ..targetSessionId = sessionId;
    final registry = DocumentFormatRegistry.standard();
    await UnifiedImportHelper.openImport(
      context,
      config: UnifiedImportConfig(
        title: context.l10n.stockCountImportItems,
        importDefinition: delegate.importDefinition,
        showQuotaBanner: false,
        taskKey: 'stock_count_import_$sessionId',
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

  Future<void> _openExportByTabSheet(BuildContext context) async {
    final bloc = context.read<StockCountDetailBloc>();
    final state = bloc.state;
    if (state is! StockCountDetailLoaded) return;

    final l10n = context.l10n;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final session = state.session;
    final uncountedCount = (session.totalItems - session.countedItems).clamp(
      0,
      session.totalItems,
    );

    final options =
        <
          ({
            StockCountFilter filter,
            String label,
            int count,
            FaIconData icon,
          })
        >[
          (
            filter: StockCountFilter.all,
            label: isRtl ? 'كشف الجرد الشامل' : 'Full Stock Count Statement',
            count: session.totalItems,
            icon: FontAwesomeIcons.boxesStacked,
          ),
          (
            filter: StockCountFilter.shortage,
            label: isRtl ? 'كشف العجز' : 'Shortage Statement',
            count: session.shortageItems,
            icon: FontAwesomeIcons.arrowTrendDown,
          ),
          (
            filter: StockCountFilter.surplus,
            label: isRtl ? 'كشف الزيادة' : 'Surplus Statement',
            count: session.surplusItems,
            icon: FontAwesomeIcons.arrowTrendUp,
          ),
          (
            filter: StockCountFilter.variance,
            label: isRtl ? 'كشف الفروقات' : 'Variance Statement',
            count: session.discrepancyItems,
            icon: FontAwesomeIcons.scaleUnbalanced,
          ),
          (
            filter: StockCountFilter.matched,
            label: isRtl ? 'كشف المطابقة' : 'Matched Statement',
            count: session.matchedItems,
            icon: FontAwesomeIcons.circleCheck,
          ),
          (
            filter: StockCountFilter.uncounted,
            label: isRtl
                ? 'كشف الأصناف غير المجرودة'
                : 'Uncounted Items Statement',
            count: uncountedCount,
            icon: FontAwesomeIcons.hourglassHalf,
          ),
        ];

    // Place the currently active tab first for one-tap access.
    final activeIndex = options.indexWhere((o) => o.filter == state.filter);
    if (activeIndex > 0) {
      final activeOption = options.removeAt(activeIndex);
      options.insert(0, activeOption);
    }

    final chosen = await showModalBottomSheet<StockCountFilter>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        final colorScheme = Theme.of(sheetCtx).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.stockCountExportPdf,
                style: Theme.of(
                  sheetCtx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isRtl
                    ? 'اختر التبويب المطلوب إنشاء الكشف وتصديره'
                    : 'Choose the tab to generate and export its statement',
                style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: options.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (_, i) {
                    final opt = options[i];
                    final isCurrent = opt.filter == state.filter;
                    return Material(
                      color: isCurrent
                          ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                          : colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: ListTile(
                        enabled: opt.count > 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        leading: FaIcon(
                          opt.icon,
                          size: AppIconSize.md,
                          color: isCurrent
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                opt.label,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(sheetCtx).textTheme.bodyMedium
                                    ?.copyWith(
                                      fontWeight: isCurrent
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                    ),
                              ),
                            ),
                            if (isCurrent) ...[
                              const SizedBox(width: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.full,
                                  ),
                                ),
                                child: Text(
                                  isRtl ? 'الحالي' : 'Active',
                                  style: Theme.of(sheetCtx).textTheme.labelSmall
                                      ?.copyWith(
                                        color: colorScheme.onPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text(
                            '${opt.count}',
                            style: Theme.of(sheetCtx).textTheme.labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        onTap: () => Navigator.of(sheetCtx).pop(opt.filter),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (chosen != null && context.mounted) {
      bloc.add(StockCountExportRequested(filter: chosen));
    }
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return _SessionActionsScope(
      sessionId: widget.sessionId,
      embeddedMode: widget.embeddedMode,
      showJumpNotifier: _showJumpNotifier,
      onAddItem: () => _showAddItemSheet(context),
      onImport: () => _openImport(context),
      onSingleScan: () => StockCountScanActions.openSingleScan(context),
      onBatchScan: () => StockCountScanActions.openBatchScan(context),
      onOpenEditSheet: _openEditSheet,
      child: BlocListener<StockCountDetailBloc, StockCountDetailState>(
        listenWhen: (prev, curr) {
          if (ModalRoute.of(context)?.isCurrent != true) return false;
          if (curr is! StockCountDetailLoaded || curr.effect == null) {
            return false;
          }
          return curr.effect!.id != _lastHandledEffectId;
        },
        listener: (context, state) {
          if (state is! StockCountDetailLoaded || state.effect == null) return;
          final effect = state.effect!;
          _lastHandledEffectId = effect.id;

          switch (effect) {
            case StockCountUnknownBarcodeEffect(:final barcode):
              StockCountScanActions.handleUnknownBarcode(
                context,
                barcode: barcode,
                onAsk: (code) => _showUnknownBarcodeSheet(context, code),
                onOpenAdd: (code) =>
                    _showAddItemSheet(context, initialBarcode: code),
              );
            case StockCountOpenItemDetailsEffect(:final item):
              _openEditSheet(context, item);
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
            case StockCountExportReadyEffect(
              :final session,
              :final items,
              :final filter,
            ):
              StockCountExportHelper.openPreview(
                context,
                session: session,
                items: items,
                filter: filter,
              );
            case StockCountDetailErrorEffect(:final message):
              AppSnackbar.show(
                context,
                message: message,
                variant: AppSnackbarVariant.error,
              );
          }
        },
        child: AppHardwareBarcodeListener(
          onBarcodeScanned: (code) =>
              StockCountScanActions.dispatchScannedCode(context, code),
          child: BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            _SessionScaffoldSlice
          >(
          selector: (state) {
            return switch (state) {
              StockCountDetailInitial() || StockCountDetailLoading() => (
                phase: _DetailPhase.loading,
                title: null,
                warehouseName: '',
                countedItems: 0,
                totalItems: 0,
                isCompleted: false,
                isFinalizing: false,
              ),
              StockCountDetailFailure() => (
                phase: _DetailPhase.failure,
                title: null,
                warehouseName: '',
                countedItems: 0,
                totalItems: 0,
                isCompleted: false,
                isFinalizing: false,
              ),
              StockCountDetailLoaded() => (
                phase: _DetailPhase.loaded,
                title: state.session.title,
                warehouseName: state.session.warehouseName,
                countedItems: state.session.countedItems,
                totalItems: state.session.totalItems,
                isCompleted: state.session.isCompleted,
                isFinalizing: state.isFinalizing,
              ),
            };
          },
          builder: (context, vm) {
            final isLoaded = vm.phase == _DetailPhase.loaded;
            return AppScaffold(
              title: vm.title ?? l10n.stockCountTitle,
              subtitle: isLoaded
                  ? '${vm.warehouseName} · ${vm.countedItems}/${vm.totalItems}'
                  : null,
              leading: widget.embeddedMode ? const SizedBox.shrink() : null,
              padding: EdgeInsets.zero,
              actions: isLoaded
                  ? [
                      IconButton(
                        tooltip: l10n.stockCountQuickMode,
                        icon: const FaIcon(
                          FontAwesomeIcons.bolt,
                          size: AppIconSize.md,
                        ),
                        onPressed: vm.isCompleted || vm.isFinalizing
                            ? null
                            : () {
                                final bloc =
                                    context.read<StockCountDetailBloc>();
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
                      if (vm.isFinalizing)
                        const SizedBox(
                          width: kMinInteractiveDimension,
                          height: kMinInteractiveDimension,
                          child: Center(
                            child: AppLoading(size: AppIconSize.md),
                          ),
                        )
                      else
                        PopupMenuButton<String>(
                          icon: const FaIcon(
                            FontAwesomeIcons.ellipsisVertical,
                            size: AppIconSize.md,
                          ),
                          onSelected: (action) {
                            switch (action) {
                              case 'rapid_scan':
                                StockCountScanActions.openRapidScan(context);
                              case 'inline_scanner':
                                context.read<StockCountDetailBloc>().add(
                                  const StockCountInlineScannerToggled(),
                                );
                              case 'import':
                                _openImport(context);
                              case 'export':
                                _openExportByTabSheet(context);
                              case 'finalize':
                                _confirmFinalize(context);
                            }
                          },
                          itemBuilder: (menuCtx) => [
                            if (!vm.isCompleted)
                              PopupMenuItem(
                                value: 'rapid_scan',
                                child: Row(
                                  children: [
                                    const FaIcon(
                                      FontAwesomeIcons.bolt,
                                      size: AppIconSize.sm,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      Directionality.of(context) ==
                                              TextDirection.rtl
                                          ? 'المسح الفوري السريع'
                                          : 'Rapid Scan',
                                    ),
                                  ],
                                ),
                              ),
                            if (!vm.isCompleted)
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
                            if (!vm.isCompleted)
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
                            if (!vm.isCompleted)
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
                    ]
                  : null,
              floatingActionButton: isLoaded && !vm.isCompleted
                  ? _StockScanSpeedDialFab(
                      showJumpNotifier: _showJumpNotifier,
                      onJumpUncounted: () => _jumpToNextUncounted(context),
                      onSingleScan: () =>
                          StockCountScanActions.openSingleScan(context),
                      onBatchScan: () =>
                          StockCountScanActions.openBatchScan(context),
                      onAddItem: () => _showAddItemSheet(context),
                    )
                  : null,
              body: const _SessionPhaseBody(),
            );
          },
        ),
        ),
      ),
    );
  }
}

class _SessionPhaseBody extends StatelessWidget {
  const _SessionPhaseBody();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = _SessionActionsScope.of(context);

    return BlocBuilder<StockCountDetailBloc, StockCountDetailState>(
      buildWhen: (prev, curr) {
        if (prev.runtimeType != curr.runtimeType) return true;
        if (prev is StockCountDetailFailure && curr is StockCountDetailFailure) {
          return prev.message != curr.message;
        }
        return false;
      },
      builder: (context, state) {
        return switch (state) {
          StockCountDetailInitial() || StockCountDetailLoading() =>
            const AppSkeletonList(hasLeading: false),
          StockCountDetailFailure(:final message) => AppErrorView(
            title: l10n.stockCountTitle,
            message: message,
            retryLabel: l10n.commonRetry,
            onRetry: () => context.read<StockCountDetailBloc>().add(
              StockCountDetailLoadRequested(scope.sessionId),
            ),
          ),
          StockCountDetailLoaded() => const _SessionLoadedBody(),
        };
      },
    );
  }
}

class _SessionLoadedBody extends StatefulWidget {
  const _SessionLoadedBody();

  @override
  State<_SessionLoadedBody> createState() => _SessionLoadedBodyState();
}

class _SessionLoadedBodyState extends State<_SessionLoadedBody> {
  final _scrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _collapseSearchNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    final state = context.read<StockCountDetailBloc>().state;
    if (state is StockCountDetailLoaded && state.searchQuery.isNotEmpty) {
      _searchCtrl.text = state.searchQuery;
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _collapseSearchNotifier.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final scope = _SessionActionsScope.of(context);
    final shouldShowJump = _scrollCtrl.position.pixels > 160;
    if (scope.showJumpNotifier.value != shouldShowJump) {
      scope.showJumpNotifier.value = shouldShowJump;
    }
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

  void _resetFilters() {
    _searchCtrl.clear();
    context.read<StockCountDetailBloc>().add(const StockCountFiltersReset());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final scope = _SessionActionsScope.of(context);

    return BlocListener<StockCountDetailBloc, StockCountDetailState>(
      listenWhen: (prev, curr) {
        if (curr is! StockCountDetailLoaded) return false;
        final prevQuery = prev is StockCountDetailLoaded
            ? prev.searchQuery
            : '';
        return prevQuery.isNotEmpty &&
            curr.searchQuery.isEmpty &&
            !_searchFocusNode.hasFocus;
      },
      listener: (context, state) {
        if (_searchCtrl.text.isNotEmpty) {
          _searchCtrl.clear();
        }
      },
      child: Column(
        children: [
          BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            StockCountSession?
          >(
            selector: (state) =>
                state is StockCountDetailLoaded ? state.session : null,
            builder: (context, session) {
              if (session == null) return const SizedBox.shrink();
              return StockCountSummaryHeader(session: session);
            },
          ),
          BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            ({bool isCompleted, bool inlineScannerOpen})
          >(
            selector: (state) => state is StockCountDetailLoaded
                ? (
                    isCompleted: state.session.isCompleted,
                    inlineScannerOpen: state.inlineScannerOpen,
                  )
                : (isCompleted: true, inlineScannerOpen: false),
            builder: (context, vm) {
              if (vm.isCompleted || !vm.inlineScannerOpen) {
                return const SizedBox.shrink();
              }
              return SizedBox(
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
              );
            },
          ),
          BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            _SessionFilterBarSlice?
          >(
            selector: (state) {
              if (state is! StockCountDetailLoaded) return null;
              return (
                searchQuery: state.searchQuery,
                filter: state.filter,
                sort: state.sort,
                totalItems: state.session.totalItems,
                countedItems: state.session.countedItems,
                surplusItems: state.session.surplusItems,
                shortageItems: state.session.shortageItems,
                discrepancyItems: state.session.discrepancyItems,
                matchedItems: state.session.matchedItems,
                totalMatching: state.totalMatching,
                positiveExpectedItems: state.session.positiveExpectedItems,
                zeroExpectedItems: state.session.zeroExpectedItems,
                negativeExpectedItems: state.session.negativeExpectedItems,
              );
            },
            builder: (context, vm) {
              if (vm == null) return const SizedBox.shrink();
              final detailBloc = context.read<StockCountDetailBloc>();
              return StockSearchFilterBar<StockCountFilter, StockItemsSort>(
                searchController: _searchCtrl,
                searchFocusNode: _searchFocusNode,
                searchHint: l10n.stockCountSearchHint,
                collapsibleSearch: true,
                collapseSearchListenable: _collapseSearchNotifier,
                searchScope: detailBloc.searchScope,
                onSearchScopeChanged: (scope) {
                  setState(() {});
                  detailBloc.add(StockCountSearchScopeChanged(scope));
                },
                onSearchChanged: (value) =>
                    detailBloc.add(StockCountSearchChanged(value)),
                onSearchClear: () {
                  _searchCtrl.clear();
                  context.read<StockCountDetailBloc>().add(
                    const StockCountSearchChanged(''),
                  );
                },
                filters: [
                  StockFilterChipItem(
                    value: StockCountFilter.all,
                    label: l10n.stockCountFilterAll,
                    count: vm.positiveExpectedItems,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.uncounted,
                    label: l10n.stockCountFilterUncounted,
                    count: (vm.totalItems - vm.countedItems).clamp(
                      0,
                      vm.totalItems,
                    ),
                    accentColor: scheme.outline,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.surplus,
                    label: l10n.inventoryStatusOverage,
                    count: vm.surplusItems,
                    accentColor: scheme.primary,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.shortage,
                    label: l10n.inventoryStatusShortage,
                    count: vm.shortageItems,
                    accentColor: scheme.error,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.matched,
                    label: l10n.stockCountFilterMatched,
                    count: vm.matchedItems,
                    accentColor: context.semanticColors.success,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.zeroExpected,
                    label: Directionality.of(context) == TextDirection.rtl
                        ? 'صفري'
                        : 'Zero',
                    count: vm.zeroExpectedItems,
                    accentColor: scheme.secondary,
                  ),
                  StockFilterChipItem(
                    value: StockCountFilter.negativeExpected,
                    label: Directionality.of(context) == TextDirection.rtl
                        ? 'سالب'
                        : 'Negative',
                    count: vm.negativeExpectedItems,
                    accentColor: scheme.error,
                  ),
                ],
                selectedFilter: vm.filter,
                defaultFilter: StockCountFilter.all,
                onFilterChanged: (filter) =>
                    context.read<StockCountDetailBloc>().add(
                      StockCountFilterChanged(filter),
                    ),
                sortOptions: [
                  StockSortOption(
                    value: StockItemsSort.nameAsc,
                    label: l10n.stockCountSortNameAsc,
                    icon: FontAwesomeIcons.arrowDownAZ,
                  ),
                  StockSortOption(
                    value: StockItemsSort.uncountedFirst,
                    label: l10n.stockCountSortUncountedFirst,
                    icon: FontAwesomeIcons.listCheck,
                  ),
                  StockSortOption(
                    value: StockItemsSort.varianceDesc,
                    label: l10n.stockCountSortVarianceDesc,
                    icon: FontAwesomeIcons.triangleExclamation,
                  ),
                  StockSortOption(
                    value: StockItemsSort.updatedDesc,
                    label: l10n.stockCountSortRecent,
                    icon: FontAwesomeIcons.clock,
                  ),
                ],
                selectedSort: vm.sort,
                defaultSort: StockItemsSort.nameAsc,
                onSortChanged: (sort) =>
                    context.read<StockCountDetailBloc>().add(
                      StockCountSortChanged(sort),
                    ),
                resultsCountText: l10n.stockCountResultsCount(
                  vm.totalMatching,
                ),
                onResetAll: _resetFilters,
              );
            },
          ),
          BlocSelector<StockCountDetailBloc, StockCountDetailState, bool>(
            selector: (s) => s is StockCountDetailLoaded && s.isQuerying,
            builder: (context, isQuerying) {
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: isQuerying
                    ? const LinearProgressIndicator(minHeight: 2.5)
                    : const SizedBox(height: 2.5),
              );
            },
          ),
          _BackgroundImportProgressBanner(
            taskKey: 'stock_count_import_${scope.sessionId}',
            onOpenImport: scope.onImport,
          ),
          BlocSelector<StockCountDetailBloc, StockCountDetailState, bool>(
            selector: (s) =>
                s is StockCountDetailLoaded && s.isProcessingAction,
            builder: (context, isProcessing) {
              final isRtl = Directionality.of(context) == TextDirection.rtl;
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: isProcessing
                    ? Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(
                                AppRadius.full,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const AppLoading(size: AppIconSize.xs),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  isRtl
                                      ? 'جاري إيجاد الصنف...'
                                      : 'Locating item...',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
          Expanded(
            child: BlocSelector<
              StockCountDetailBloc,
              StockCountDetailState,
              _SessionItemsSlice?
            >(
              selector: (state) {
                if (state is! StockCountDetailLoaded) return null;
                return (
                  items: state.items,
                  isLoadingMore: state.isLoadingMore,
                  lastScannedItemId: state.lastScannedItemId,
                  pendingItemIds: state.pendingItemIds,
                  isCompleted: state.session.isCompleted,
                  activeUnit: state.activeUnit,
                  totalItems: state.session.totalItems,
                );
              },
              builder: (context, vm) {
                if (vm == null) return const SizedBox.shrink();

                if (vm.items.isEmpty) {
                  if (vm.totalItems > 0) {
                    return AppEmptyView(
                      icon: FontAwesomeIcons.magnifyingGlass,
                      title: l10n.stockCountNoMatchingResults,
                      message: l10n.stockCountNoMatchingHint,
                      action: AppButton(
                        label: l10n.stockCountResetFilters,
                        onPressed: _resetFilters,
                      ),
                    );
                  }
                  return AppEmptyView(
                    icon: FontAwesomeIcons.barcode,
                    title: l10n.stockCountEmptyItems,
                    message: l10n.stockCountTapToCountHint,
                    action: vm.isCompleted
                        ? null
                        : AppButton(
                            label: l10n.stockCountImportItems,
                            onPressed: scope.onImport,
                          ),
                  );
                }

                return AppSlidableAutoCloseGroup(
                  child: ListView.separated(
                    controller: _scrollCtrl,
                    addAutomaticKeepAlives: false,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.xxxl,
                    ),
                    itemCount: vm.items.length + (vm.isLoadingMore ? 1 : 0),
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      if (index >= vm.items.length) {
                        return const Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: AppLoading(size: AppIconSize.lg),
                        );
                      }
                      final item = vm.items[index];
                      final isHighlighted = item.id == vm.lastScannedItemId;
                      final isPending = vm.pendingItemIds.contains(item.id);
                      return RepaintBoundary(
                        key: ValueKey(item.id),
                        child: Opacity(
                          opacity: isPending ? 0.72 : 1.0,
                          child: AppSlidable(
                            groupTag: 'stock_items',
                            enabled: !vm.isCompleted,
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
                              isReadOnly: vm.isCompleted,
                              isHighlighted: isHighlighted,
                              onIncrement: () {
                                final next = item.countedBreakdown.addToLevel(
                                  1,
                                  vm.activeUnit,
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
                                  vm.activeUnit,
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
                              onMatchExpected:
                                  (item.expectedBreakdown.main < 0 ||
                                      item.expectedBreakdown.sub < 0 ||
                                      item.expectedBreakdown.analytical < 0)
                                  ? null
                                  : () {
                                      context.read<StockCountDetailBloc>().add(
                                        StockCountItemMatchedExpected(item.id),
                                      );
                                    },
                              onEdit: () {
                                _collapseSearchNotifier.value++;
                                scope.onOpenEditSheet(context, item);
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          BlocSelector<StockCountDetailBloc, StockCountDetailState, bool>(
            selector: (state) =>
                state is StockCountDetailLoaded && state.session.isCompleted,
            builder: (context, isCompleted) {
              if (!isCompleted) return const SizedBox.shrink();
              return Container(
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
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StockScanSpeedDialFab extends StatefulWidget {
  const _StockScanSpeedDialFab({
    required this.showJumpNotifier,
    required this.onJumpUncounted,
    required this.onSingleScan,
    required this.onBatchScan,
    required this.onAddItem,
  });

  final ValueNotifier<bool> showJumpNotifier;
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
        ] else
          ValueListenableBuilder<bool>(
            valueListenable: widget.showJumpNotifier,
            builder: (context, showJump, _) {
              if (!showJump) return const SizedBox.shrink();
              return BlocSelector<
                StockCountDetailBloc,
                StockCountDetailState,
                bool
              >(
                selector: (state) =>
                    state is StockCountDetailLoaded &&
                    state.items.any((i) => !i.isCounted),
                builder: (context, hasUncounted) {
                  if (!hasUncounted) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: FloatingActionButton.small(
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
                  );
                },
              );
            },
          ),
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
    required this.searchItems,
    required this.barcode,
    required this.title,
    required this.searchHint,
    required this.emptyTitle,
    required this.emptyHint,
  });

  final Future<List<StockCountItem>> Function(String query) searchItems;
  final String barcode;
  final String title;
  final String searchHint;
  final String emptyTitle;
  final String emptyHint;

  @override
  State<_LinkBarcodeBottomSheet> createState() =>
      _LinkBarcodeBottomSheetState();
}

class _LinkBarcodeBottomSheetState extends State<_LinkBarcodeBottomSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<StockCountItem> _results = const [];
  bool _isLoading = true;
  int _searchEpoch = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_runSearch(''));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      unawaited(_runSearch(''));
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 180), () {
      unawaited(_runSearch(query));
    });
  }

  Future<void> _runSearch(String query) async {
    final epoch = ++_searchEpoch;
    if (mounted) {
      setState(() => _isLoading = true);
    }
    final items = await widget.searchItems(query);
    if (!mounted || epoch != _searchEpoch) return;
    setState(() {
      _results = items;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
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
              onChanged: _onQueryChanged,
              onClear: () {
                _ctrl.clear();
                _onQueryChanged('');
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: _isLoading
                  ? const Center(child: AppLoading())
                  : _results.isEmpty
                  ? AppEmptyView(
                      icon: FontAwesomeIcons.magnifyingGlass,
                      title: widget.emptyTitle,
                      message: widget.emptyHint,
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final item = _results[index];
                        return ListTile(
                          key: ValueKey(item.id),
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
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  late final TextEditingController _barcodeCtrl;
  final _unitCtrl = TextEditingController(text: 'pcs');
  final _subFactorCtrl = TextEditingController(text: '1');
  final _analyticalFactorCtrl = TextEditingController(text: '1');
  late final TextEditingController _countedMainCtrl;
  final _countedSubCtrl = TextEditingController(text: '0');
  final _countedAnalyticalCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();

  int get _subFactor =>
      (int.tryParse(_subFactorCtrl.text.trim()) ?? 1).clamp(1, 100000);

  int get _analyticalFactor =>
      (int.tryParse(_analyticalFactorCtrl.text.trim()) ?? 1).clamp(1, 100000);

  @override
  void initState() {
    super.initState();
    _barcodeCtrl = TextEditingController(text: widget.initialBarcode);
    _skuCtrl.text = widget.initialBarcode;
    _countedMainCtrl = TextEditingController(
      text: widget.initialBarcode.isNotEmpty ? '1' : '0',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _unitCtrl.dispose();
    _subFactorCtrl.dispose();
    _analyticalFactorCtrl.dispose();
    _countedMainCtrl.dispose();
    _countedSubCtrl.dispose();
    _countedAnalyticalCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final result = await BarcodeScannerHelper.openScanner(context);
    if (result == null || !mounted) return;
    await HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() {
      _barcodeCtrl.text = result.rawValue;
      if (_skuCtrl.text.trim().isEmpty) {
        _skuCtrl.text = result.rawValue;
      }
    });
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final barcode = _barcodeCtrl.text.trim();
    final unit = _unitCtrl.text.trim().isEmpty ? 'pcs' : _unitCtrl.text.trim();
    final subFactor = _subFactor;
    final analyticalFactor = _analyticalFactor;
    final countedMain =
        (int.tryParse(_countedMainCtrl.text.trim()) ?? 0).clamp(0, 1 << 30);
    final countedSub = subFactor > 1
        ? (int.tryParse(_countedSubCtrl.text.trim()) ?? 0).clamp(0, 1 << 30)
        : 0;
    final countedAnalytical = analyticalFactor > 1
        ? (int.tryParse(_countedAnalyticalCtrl.text.trim()) ?? 0).clamp(
            0,
            1 << 30,
          )
        : 0;
    final hasCount =
        countedMain > 0 || countedSub > 0 || countedAnalytical > 0;

    Navigator.of(context).pop(
      StockCountItemInput(
        sessionId: widget.sessionId,
        sku: sku.isEmpty ? barcode : sku,
        barcode: barcode.isEmpty ? sku : barcode,
        name: name,
        unit: unit,
        subUnitFactor: subFactor,
        analyticalUnitFactor: analyticalFactor,
        countedMainQty: countedMain,
        countedSubQty: countedSub,
        countedAnalyticalQty: countedAnalytical,
        isCounted: hasCount,
        notes: _notesCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final hasSub = _subFactor > 1;
    final hasAnalytical = _analyticalFactor > 1;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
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
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.stockCountItemRequiredFields
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _skuCtrl,
                    label: l10n.stockCountItemSku,
                    textInputAction: TextInputAction.next,
                    validator: (_) {
                      if (_skuCtrl.text.trim().isEmpty &&
                          _barcodeCtrl.text.trim().isEmpty) {
                        return l10n.stockCountItemRequiredFields;
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _unitCtrl,
                    label: isRtl ? 'الوحدة' : 'Unit',
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _barcodeCtrl,
              label: l10n.stockCountItemBarcode,
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                onPressed: _scanBarcode,
                tooltip: l10n.stockCountScanSingle,
                constraints: const BoxConstraints(
                  minWidth: kMinInteractiveDimension,
                  minHeight: kMinInteractiveDimension,
                ),
                icon: const FaIcon(
                  FontAwesomeIcons.barcode,
                  size: AppIconSize.md,
                ),
              ),
              validator: (_) {
                if (_skuCtrl.text.trim().isEmpty &&
                    _barcodeCtrl.text.trim().isEmpty) {
                  return l10n.stockCountItemRequiredFields;
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _subFactorCtrl,
                    label: l10n.stockCountSubFactor,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _analyticalFactorCtrl,
                    label: l10n.stockCountAnalyticalFactor,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.stockCountCountedQty,
              style: context.textTheme.labelMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _countedMainCtrl,
                    label: l10n.stockCountMainQty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: hasSub || hasAnalytical
                        ? TextInputAction.next
                        : TextInputAction.done,
                  ),
                ),
                if (hasSub) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _countedSubCtrl,
                      label: l10n.stockCountSubQty,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textInputAction: hasAnalytical
                          ? TextInputAction.next
                          : TextInputAction.done,
                    ),
                  ),
                ],
                if (hasAnalytical) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _countedAnalyticalCtrl,
                      label: l10n.stockCountAnalyticalQty,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _notesCtrl,
              label: l10n.stockCountNotesHint,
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
      ),
    );
  }
}

class _BackgroundImportProgressBanner extends StatelessWidget {
  const _BackgroundImportProgressBanner({
    required this.taskKey,
    required this.onOpenImport,
  });

  final String taskKey;
  final VoidCallback onOpenImport;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: UnifiedImportTaskManager.instance,
      builder: (context, _) {
        final task = UnifiedImportTaskManager.instance.taskFor(taskKey);
        if (task == null) return const SizedBox.shrink();

        final isError = task.errorMessage != null && !task.isRunning;
        final isDone = !task.isRunning && task.report != null;
        final pct = task.progress?.fraction != null
            ? ' (${(task.progress!.fraction! * 100).round()}%)'
            : '';

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Material(
            color: isError
                ? colors.errorContainer
                : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              onTap: onOpenImport,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isError
                              ? Icons.error_outline_rounded
                              : (isDone
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.downloading_rounded),
                          size: 18,
                          color: isError
                              ? colors.error
                              : (isDone
                                    ? context.semanticColors.success
                                    : colors.primary),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            task.isRunning
                                ? (isRtl
                                      ? 'استيراد بالخلفية: ${task.fileName}$pct'
                                      : 'Importing: ${task.fileName}$pct')
                                : isError
                                ? (isRtl
                                      ? 'تعذّر إكمال الاستيراد: ${task.fileName}'
                                      : 'Import failed: ${task.fileName}')
                                : (isRtl
                                      ? 'اكتمل الاستيراد: ${task.report!.importedCount} صنف'
                                      : 'Imported ${task.report!.importedCount} items'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        TextButton(
                          onPressed: onOpenImport,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(
                            task.isRunning
                                ? (isRtl ? 'متابعة التقدم' : 'View Progress')
                                : (isRtl ? 'عرض التقرير' : 'View Report'),
                          ),
                        ),
                        if (!task.isRunning)
                          IconButton(
                            onPressed: () => UnifiedImportTaskManager.instance
                                .clearTask(taskKey),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    if (task.isRunning) ...[
                      const SizedBox(height: AppSpacing.xs),
                      LinearProgressIndicator(
                        value: task.progress?.fraction,
                        minHeight: 3,
                      ),
                      if ((task.progress?.message ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          task.progress?.message ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
