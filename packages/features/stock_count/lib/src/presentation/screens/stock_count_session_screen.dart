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
import '../../domain/entities/stock_count_settings.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../domain/repositories/stock_count_repository.dart';
import '../../domain/services/stock_count_import_delegate.dart';
import '../../domain/services/stock_count_streaming_persistence_adapter.dart';
import '../../locator.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import '../widgets/stock_add_item_sheet.dart';
import '../widgets/stock_background_import_banner.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_count_item_tile.dart';
import '../widgets/stock_count_scan_actions.dart';
import '../widgets/stock_count_session_actions.dart';
import '../widgets/stock_count_summary_header.dart';
import '../widgets/stock_filter_sort_presets.dart';
import '../widgets/stock_link_barcode_sheet.dart';
import '../widgets/stock_scan_speed_dial_fab.dart';
import '../widgets/stock_search_filter_bar.dart';

enum _DetailPhase { loading, failure, loaded }

typedef _SessionScaffoldSlice = ({
  _DetailPhase phase,
  String? title,
  String warehouseName,
  int countedItems,
  int totalItems,
  bool isCompleted,
  bool isFinalizing,
  bool isBlindCount,
  bool inlineScannerOpen,
  String? lockPinHash,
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
  bool isBlindCount,
});

typedef _SessionItemsSlice = ({
  List<StockCountItem> items,
  bool isLoadingMore,
  String? lastScannedItemId,
  Set<String> pendingItemIds,
  bool isCompleted,
  bool isBlindCount,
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
      sessionId != oldWidget.sessionId ||
      embeddedMode != oldWidget.embeddedMode;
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
  ) => StockCountSessionActions.openEditSheet(context, item);

  Future<void> _jumpToNextUncounted(BuildContext context) async {
    final bloc = context.read<StockCountDetailBloc>();
    if (bloc.state is! StockCountDetailLoaded) return;
    final nextUncounted = await bloc.findNextUncountedItem();
    if (nextUncounted == null || !context.mounted) return;
    await _openEditSheet(context, nextUncounted);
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
      builder: (sheetCtx) => StockLinkBarcodeSheet(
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

  Future<void> _exportBlindPackage(BuildContext context) async {
    final state = context.read<StockCountDetailBloc>().state;
    if (state is! StockCountDetailLoaded) return;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final items = await getIt<StockCountRepository>().listItems(
      widget.sessionId,
    );
    if (!context.mounted) return;
    final dataset = StockCountExportHelper.buildBlindPackageDataset(
      session: state.session,
      items: items,
      isRtl: isRtl,
    );
    await UnifiedPrintHelper.openPreview(
      context,
      config: UnifiedPrintConfig(
        title: dataset.definition.title,
        fileNamePrefix: 'blind_package_${widget.sessionId.substring(0, 8)}',
        datasetBuilder: (_) => Future.value(dataset),
        reportDefinition: ReportDefinition(
          id: 'stock_count_blind_package_report',
          title: dataset.definition.title,
          columns: dataset.definition.columns,
          textDirection: isRtl
              ? DocumentTextDirection.rtl
              : DocumentTextDirection.ltr,
        ),
      ),
    );
  }

  Future<void> _toggleBlindMode(
    BuildContext context, {
    required bool nextBlind,
    required String? lockPinHash,
  }) async {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final effectivePinHash =
        lockPinHash ?? StockCountSettings.current.supervisorPinHash;
    if (!nextBlind && effectivePinHash != null && effectivePinHash.isNotEmpty) {
      final pinCtrl = TextEditingController();
      final entered = await showDialog<String>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text(isRtl ? 'رمز المشرف' : 'Supervisor PIN'),
          content: AppTextField(
            controller: pinCtrl,
            label: isRtl ? 'أدخل رمز المشرف' : 'Enter Supervisor PIN',
            obscureText: true,
            keyboardType: TextInputType.number,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(context.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(pinCtrl.text),
              child: Text(isRtl ? 'تأكيد' : 'Unlock'),
            ),
          ],
        ),
      );
      pinCtrl.dispose();
      if (entered == null || !context.mounted) return;
      if (!StockCountSettings.verifySupervisorPin(entered, effectivePinHash)) {
        AppSnackbar.show(
          context,
          message: isRtl ? 'رمز المشرف غير صحيح' : 'Invalid supervisor PIN',
          variant: AppSnackbarVariant.error,
        );
        return;
      }
    }

    await getIt<StockCountRepository>().setSessionBlindMode(
      sessionId: widget.sessionId,
      isBlindCount: nextBlind,
      lockPinHash: effectivePinHash,
    );
    if (!context.mounted) return;
    widget.onSessionMutated?.call();
    context.read<StockCountDetailBloc>().add(
      StockCountDetailLoadRequested(widget.sessionId),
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
            label: session.isBlindCount
                ? (isRtl ? 'كشف الجرد الفعلي (أعمى)' : 'Blind Count Statement')
                : (isRtl ? 'كشف الجرد الشامل' : 'Full Stock Count Statement'),
            count: session.isBlindCount
                ? session.countedItems
                : session.visibleTotalItems,
            icon: FontAwesomeIcons.boxesStacked,
          ),
          if (!session.isBlindCount) ...[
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
          ],
          if (session.isBlindCount)
            (
              filter: StockCountFilter.counted,
              label: isRtl ? 'كشف الأصناف المجرودة' : 'Counted Items Statement',
              count: session.countedItems,
              icon: FontAwesomeIcons.clipboardCheck,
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
      await StockCountExportHelper.openPreviewForSession(
        context,
        session: session,
        repository: getIt<StockCountRepository>(),
        filter: chosen,
      );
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
      builder: (_) => StockAddItemSheet(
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
          child:
              BlocSelector<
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
                      isBlindCount: false,
                      inlineScannerOpen: false,
                      lockPinHash: null,
                    ),
                    StockCountDetailFailure() => (
                      phase: _DetailPhase.failure,
                      title: null,
                      warehouseName: '',
                      countedItems: 0,
                      totalItems: 0,
                      isCompleted: false,
                      isFinalizing: false,
                      isBlindCount: false,
                      inlineScannerOpen: false,
                      lockPinHash: null,
                    ),
                    StockCountDetailLoaded() => (
                      phase: _DetailPhase.loaded,
                      title: state.session.title,
                      warehouseName: state.session.warehouseName,
                      countedItems: state.session.countedItems,
                      totalItems: state.session.visibleTotalItems,
                      isCompleted: state.session.isCompleted,
                      isFinalizing: state.isFinalizing,
                      isBlindCount: state.session.isBlindCount,
                      inlineScannerOpen: state.inlineScannerOpen,
                      lockPinHash: state.session.lockPinHash,
                    ),
                  };
                },
                builder: (context, vm) {
                  final isLoaded = vm.phase == _DetailPhase.loaded;
                  final isRtl = Directionality.of(context) == TextDirection.rtl;
                  return AppScaffold(
                    title: vm.title ?? l10n.stockCountTitle,
                    subtitle: isLoaded
                        ? '${vm.warehouseName} · ${vm.countedItems}/${vm.totalItems}'
                              '${vm.isBlindCount ? (isRtl ? ' · جرد أعمى' : ' · Blind') : ''}'
                        : null,
                    leading: widget.embeddedMode
                        ? const SizedBox.shrink()
                        : null,
                    padding: EdgeInsets.zero,
                    actions: isLoaded
                        ? [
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
                                    case 'add_item':
                                      _showAddItemSheet(context);
                                    case 'import':
                                      _openImport(context);
                                    case 'export':
                                      _openExportByTabSheet(context);
                                    case 'export_blind_package':
                                      _exportBlindPackage(context);
                                    case 'toggle_blind_mode':
                                      _toggleBlindMode(
                                        context,
                                        nextBlind: !vm.isBlindCount,
                                        lockPinHash: vm.lockPinHash,
                                      );
                                    case 'finalize':
                                      StockCountSessionActions.confirmFinalize(
                                        context,
                                      );
                                  }
                                },
                                itemBuilder: (menuCtx) => [
                                  if (!vm.isCompleted)
                                    _sessionMenuItem(
                                      'add_item',
                                      FontAwesomeIcons.plus,
                                      l10n.stockCountAddItem,
                                    ),
                                  if (!vm.isCompleted)
                                    _sessionMenuItem(
                                      'import',
                                      FontAwesomeIcons.fileImport,
                                      l10n.stockCountImportItems,
                                    ),
                                  _sessionMenuItem(
                                    'export',
                                    FontAwesomeIcons.print,
                                    l10n.stockCountExportPdf,
                                  ),
                                  if (!vm.isBlindCount)
                                    _sessionMenuItem(
                                      'export_blind_package',
                                      FontAwesomeIcons.userShield,
                                      isRtl
                                          ? 'تصدير حزمة جرد أعمى للمندوب'
                                          : 'Export Blind Count Package',
                                    ),
                                  _sessionMenuItem(
                                    'toggle_blind_mode',
                                    vm.isBlindCount
                                        ? FontAwesomeIcons.lockOpen
                                        : FontAwesomeIcons.eyeSlash,
                                    vm.isBlindCount
                                        ? (isRtl
                                              ? 'فتح وضع الإشراف (إظهار الدفتري)'
                                              : 'Unlock Supervisor View')
                                        : (isRtl
                                              ? 'تفعيل الجرد الأعمى (إخفاء الدفتري)'
                                              : 'Enable Blind Count Mode'),
                                  ),
                                  if (!vm.isCompleted)
                                    _sessionMenuItem(
                                      'finalize',
                                      FontAwesomeIcons.circleCheck,
                                      l10n.stockCountFinalize,
                                    ),
                                ],
                              ),
                          ]
                        : null,
                    floatingActionButton: isLoaded && !vm.isCompleted
                        ? StockScanSpeedDialFab(
                            showJumpNotifier: _showJumpNotifier,
                            isInlineScannerOpen: vm.inlineScannerOpen,
                            onToggleInlineScanner: () => context
                                .read<StockCountDetailBloc>()
                                .add(const StockCountInlineScannerToggled()),
                            onJumpUncounted: () =>
                                _jumpToNextUncounted(context),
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

  PopupMenuItem<String> _sessionMenuItem(
    String value,
    FaIconData icon,
    String label,
  ) => PopupMenuItem<String>(
    value: value,
    child: Row(
      children: [
        FaIcon(icon, size: AppIconSize.sm),
        const SizedBox(width: AppSpacing.sm),
        Text(label),
      ],
    ),
  );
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
        if (prev is StockCountDetailFailure &&
            curr is StockCountDetailFailure) {
          return prev.message != curr.message;
        }
        return false;
      },
      builder: (context, state) {
        return switch (state) {
          StockCountDetailInitial() ||
          StockCountDetailLoading() => const AppSkeletonList(hasLeading: false),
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
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppBarcodeScannerView(
                      config: const BarcodeScanConfig(
                        autoCloseOnDetect: false,
                        enableZoom: false,
                        allowGalleryPick: false,
                      ),
                      onDetect: (result) {
                        if (ModalRoute.of(context)?.isCurrent != true) return;
                        final bloc = context.read<StockCountDetailBloc>();
                        final st = bloc.state;
                        if (st is StockCountDetailLoaded &&
                            st.isProcessingAction) {
                          return;
                        }
                        HapticFeedback.mediumImpact();
                        bloc.add(StockCountBarcodeScanned(result.rawValue));
                      },
                    ),
                    PositionedDirectional(
                      top: AppSpacing.xs,
                      end: AppSpacing.xs,
                      child: IconButton.filledTonal(
                        tooltip: l10n.commonCancel,
                        onPressed: () => context
                            .read<StockCountDetailBloc>()
                            .add(const StockCountInlineScannerToggled()),
                        style: IconButton.styleFrom(
                          backgroundColor: scheme.surface.withValues(
                            alpha: 0.78,
                          ),
                          foregroundColor: scheme.onSurface,
                        ),
                        icon: const FaIcon(
                          FontAwesomeIcons.xmark,
                          size: AppIconSize.sm,
                        ),
                      ),
                    ),
                  ],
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
                positiveExpectedItems: state.session.visibleTotalItems,
                zeroExpectedItems: state.session.zeroExpectedItems,
                negativeExpectedItems: state.session.negativeExpectedItems,
                isBlindCount: state.session.isBlindCount,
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
                filters: buildStockCountFilterChips(
                  context,
                  visibleTotalItems: vm.positiveExpectedItems,
                  countedItems: vm.countedItems,
                  surplusItems: vm.surplusItems,
                  shortageItems: vm.shortageItems,
                  matchedItems: vm.matchedItems,
                  zeroExpectedItems: vm.zeroExpectedItems,
                  negativeExpectedItems: vm.negativeExpectedItems,
                  isBlindCount: vm.isBlindCount,
                ),
                selectedFilter: vm.filter,
                defaultFilter: StockCountFilter.all,
                onFilterChanged: (filter) =>
                    context.read<StockCountDetailBloc>().add(
                      StockCountFilterChanged(filter),
                    ),
                sortOptions: buildStockCountSortOptions(
                  context,
                  isBlindCount: vm.isBlindCount,
                ),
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
          StockBackgroundImportBanner(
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
          BlocSelector<
            StockCountDetailBloc,
            StockCountDetailState,
            ({
              StockCountItem? spotlightItem,
              bool inlineScannerOpen,
              bool isCompleted,
              bool isBlindCount,
            })?
          >(
            selector: (state) {
              if (state is! StockCountDetailLoaded) return null;
              return (
                spotlightItem: state.spotlightItem,
                inlineScannerOpen: state.inlineScannerOpen,
                isCompleted: state.session.isCompleted,
                isBlindCount: state.session.isBlindCount,
              );
            },
            builder: (context, vm) {
              final spotlight = vm?.spotlightItem;
              if (vm == null ||
                  !vm.inlineScannerOpen ||
                  vm.isCompleted ||
                  spotlight == null) {
                return const SizedBox.shrink();
              }
              final isRtl = Directionality.of(context) == TextDirection.rtl;
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        FaIcon(
                          FontAwesomeIcons.barcode,
                          size: AppIconSize.xs,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          isRtl ? 'آخر صنف تم مسحه' : 'Last Scanned Item',
                          style: context.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    StockCountItemTile(
                      item: spotlight,
                      isReadOnly: vm.isCompleted,
                      isHighlighted: true,
                      isBlindMode: vm.isBlindCount,
                      onIncrement: () => StockCountSessionActions.adjustItem(
                        context,
                        spotlight,
                        StockCountUnitLevel.main,
                        1,
                      ),
                      onDecrement: () => StockCountSessionActions.adjustItem(
                        context,
                        spotlight,
                        StockCountUnitLevel.main,
                        -1,
                      ),
                      onMatchExpected: null,
                      onEdit: () {
                        _collapseSearchNotifier.value++;
                        scope.onOpenEditSheet(context, spotlight);
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child:
                BlocSelector<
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
                      isBlindCount: state.session.isBlindCount,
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

                    return ListView.separated(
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
                        final canSwipeMatch =
                            !vm.isBlindCount &&
                            item.expectedBreakdown.main >= 0 &&
                            item.expectedBreakdown.sub >= 0 &&
                            item.expectedBreakdown.analytical >= 0 &&
                            item.varianceKind != StockVarianceKind.matched;
                        final canSwipeReset = item.isCounted;

                        Widget tile = StockCountItemTile(
                          item: item,
                          isReadOnly: vm.isCompleted,
                          isHighlighted: isHighlighted,
                          isBlindMode: vm.isBlindCount,
                          onIncrement: () =>
                              StockCountSessionActions.adjustItem(
                                context,
                                item,
                                vm.activeUnit,
                                1,
                              ),
                          onDecrement: () =>
                              StockCountSessionActions.adjustItem(
                                context,
                                item,
                                vm.activeUnit,
                                -1,
                              ),
                          onMatchExpected: canSwipeMatch
                              ? () {
                                  context.read<StockCountDetailBloc>().add(
                                    StockCountItemMatchedExpected(item.id),
                                  );
                                }
                              : null,
                          onEdit: () {
                            _collapseSearchNotifier.value++;
                            scope.onOpenEditSheet(context, item);
                          },
                        );

                        if (!vm.isCompleted &&
                            (canSwipeMatch || canSwipeReset)) {
                          tile = AppSlidable(
                            startActions: canSwipeMatch
                                ? [
                                    AppSlidableAction.primary(
                                      label: l10n.stockCountSwipeMatch,
                                      icon: FontAwesomeIcons.check,
                                      onPressed: (_) {
                                        context
                                            .read<StockCountDetailBloc>()
                                            .add(
                                              StockCountItemMatchedExpected(
                                                item.id,
                                              ),
                                            );
                                      },
                                    ),
                                  ]
                                : const [],
                            endActions: canSwipeReset
                                ? [
                                    AppSlidableAction.delete(
                                      label: l10n.stockCountSwipeReset,
                                      icon: FontAwesomeIcons.rotateLeft,
                                      onPressed: (_) {
                                        context
                                            .read<StockCountDetailBloc>()
                                            .add(
                                              StockCountItemResetToUncounted(
                                                item.id,
                                              ),
                                            );
                                      },
                                    ),
                                  ]
                                : const [],
                            child: tile,
                          );
                        }

                        if (isPending) {
                          tile = Opacity(opacity: 0.72, child: tile);
                        }

                        return RepaintBoundary(
                          key: ValueKey(item.id),
                          child: tile,
                        );
                      },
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
