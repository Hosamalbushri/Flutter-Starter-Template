import 'package:app_ui/app_ui.dart';
import 'package:architecture/architecture.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_count_session.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../../domain/services/stock_count_import_delegate.dart';
import '../../domain/usecases/list_session_items.dart';
import '../../locator.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import '../widgets/quick_count_bottom_sheet.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_count_item_tile.dart';
import '../widgets/stock_count_summary_header.dart';
import 'quick_stock_count_screen.dart';

class StockCountSessionScreen extends StatelessWidget {
  const StockCountSessionScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<StockCountDetailBloc>()
            ..add(StockCountDetailLoadRequested(sessionId)),
      child: _StockCountSessionView(sessionId: sessionId),
    );
  }
}

class _StockCountSessionView extends StatelessWidget {
  const _StockCountSessionView({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<StockCountDetailBloc, StockCountDetailState>(
      listener: (context, state) async {
        if (state is! StockCountDetailLoaded) return;
        if (state.infoMessage != null) {
          AppSnackbar.show(
            context,
            message: state.infoMessage!,
            variant: AppSnackbarVariant.success,
          );
        }
        if (state.errorMessage != null) {
          AppSnackbar.show(
            context,
            message: state.errorMessage!,
            variant: AppSnackbarVariant.error,
          );
        }
        final unknown = state.unknownBarcode;
        if (unknown != null) {
          context.read<StockCountDetailBloc>().add(
            const StockCountUnknownBarcodeDismissed(),
          );
          final add = await AppConfirmDialog.show(
            context,
            title: l10n.stockCountAddItem,
            message: l10n.stockCountBarcodeUnknown(unknown),
            confirmLabel: l10n.stockCountAddItem,
            cancelLabel: l10n.commonCancel,
          );
          if (add && context.mounted) {
            await _showAddItemDialog(context, initialBarcode: unknown);
          }
        }
      },
      builder: (context, state) {
        return switch (state) {
          StockCountDetailInitial() || StockCountDetailLoading() => AppScaffold(
            title: l10n.stockCountTitle,
            padding: EdgeInsets.zero,
            body: const AppLoading(),
          ),
          StockCountDetailFailure(:final message) => AppScaffold(
            title: l10n.stockCountTitle,
            padding: EdgeInsets.zero,
            body: AppErrorView(
              title: l10n.stockCountTitle,
              message: message,
              retryLabel: l10n.commonRetry,
              onRetry: () => context.read<StockCountDetailBloc>().add(
                StockCountDetailLoadRequested(sessionId),
              ),
            ),
          ),
          StockCountDetailLoaded(
            :final session,
            :final items,
            :final filter,
            :final activeUnit,
            :final inlineScannerOpen,
            :final hasMore,
            :final isLoadingMore,
            :final lastScannedItemId,
          ) =>
            _LoadedScaffold(
              session: session,
              items: items,
              filter: filter,
              activeUnit: activeUnit,
              inlineScannerOpen: inlineScannerOpen,
              hasMore: hasMore,
              isLoadingMore: isLoadingMore,
              lastScannedItemId: lastScannedItemId,
              onAddItem: () => _showAddItemDialog(context),
              onImport: () => _openImport(context, session.id),
              onSingleScan: () => _openSingleScan(context),
              onBatchScan: () => _openBatchScan(context),
            ),
        };
      },
    );
  }

  Future<void> _openSingleScan(BuildContext context) async {
    final result = await Navigator.of(context).push<BarcodeScanResult>(
      MaterialPageRoute(builder: (_) => const AppBarcodeScannerScreen()),
    );
    if (result != null && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        StockCountBarcodeScanned(result.rawValue),
      );
    }
  }

  Future<void> _openBatchScan(BuildContext context) async {
    final results = await Navigator.of(context).push<List<BarcodeBatchItem>>(
      MaterialPageRoute(builder: (_) => const AppBarcodeBatchScannerScreen()),
    );
    if (results != null && results.isNotEmpty && context.mounted) {
      context.read<StockCountDetailBloc>().add(StockCountBatchScanned(results));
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
            context.read<StockCountDetailBloc>().add(
              StockCountDetailLoadRequested(sessionId),
            );
          }
        },
      ),
    );
  }

  Future<void> _showAddItemDialog(
    BuildContext context, {
    String initialBarcode = '',
  }) async {
    final input = await showDialog<StockCountItemInput>(
      context: context,
      builder: (_) => _AddItemDialog(
        sessionId: sessionId,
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
    required this.filter,
    required this.activeUnit,
    required this.inlineScannerOpen,
    required this.hasMore,
    required this.isLoadingMore,
    required this.lastScannedItemId,
    required this.onAddItem,
    required this.onImport,
    required this.onSingleScan,
    required this.onBatchScan,
  });

  final StockCountSession session;
  final List<StockCountItem> items;
  final StockCountFilter filter;
  final StockCountUnitLevel activeUnit;
  final bool inlineScannerOpen;
  final bool hasMore;
  final bool isLoadingMore;
  final String? lastScannedItemId;
  final VoidCallback onAddItem;
  final VoidCallback onImport;
  final VoidCallback onSingleScan;
  final VoidCallback onBatchScan;

  @override
  State<_LoadedScaffold> createState() => _LoadedScaffoldState();
}

class _LoadedScaffoldState extends State<_LoadedScaffold> {
  final _scrollCtrl = ScrollController();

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
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients || !widget.hasMore || widget.isLoadingMore) {
      return;
    }
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    final currentScroll = _scrollCtrl.position.pixels;
    if (maxScroll > 0 && currentScroll >= maxScroll * 0.8) {
      context.read<StockCountDetailBloc>().add(
        const StockCountNextPageRequested(),
      );
    }
  }

  Future<void> _exportSession(BuildContext context) async {
    final res = await getIt<ListSessionItemsUseCase>()(widget.session.id);
    if (!context.mounted) return;
    switch (res) {
      case Ok(value: final allItems):
        await StockCountExportHelper.openPreview(
          context,
          session: widget.session,
          items: allItems,
        );
      case Err(:final failure):
        AppSnackbar.show(
          context,
          message: failure.message,
          variant: AppSnackbarVariant.error,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AppScaffold(
      title: widget.session.title,
      padding: EdgeInsets.zero,
      actions: [
        if (!widget.session.isCompleted)
          IconButton(
            icon: const Icon(Icons.flash_on_rounded),
            tooltip: l10n.stockCountQuickMode,
            onPressed: () {
              final bloc = context.read<StockCountDetailBloc>();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BlocProvider.value(
                    value: bloc,
                    child: const QuickStockCountScreen(),
                  ),
                ),
              );
            },
          ),
        if (!widget.session.isCompleted)
          IconButton(
            icon: Icon(
              widget.inlineScannerOpen
                  ? Icons.videocam_off_outlined
                  : Icons.qr_code_scanner_rounded,
            ),
            tooltip: l10n.stockCountInlineScanner,
            onPressed: () => context.read<StockCountDetailBloc>().add(
              const StockCountInlineScannerToggled(),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.upload_file_outlined),
          tooltip: l10n.stockCountImportItems,
          onPressed: widget.session.isCompleted ? null : widget.onImport,
        ),
        IconButton(
          icon: const Icon(Icons.print_outlined),
          tooltip: l10n.stockCountExportPdf,
          onPressed: () => _exportSession(context),
        ),
        if (!widget.session.isCompleted)
          IconButton(
            icon: const Icon(Icons.check_circle_outline),
            tooltip: l10n.stockCountFinalize,
            onPressed: () async {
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
            },
          ),
      ],
      floatingActionButton: widget.session.isCompleted
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.small(
                  heroTag: 'stock_add_item',
                  onPressed: widget.onAddItem,
                  tooltip: l10n.stockCountAddItem,
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: AppSpacing.sm),
                FloatingActionButton.extended(
                  heroTag: 'stock_batch_scan',
                  onPressed: widget.onBatchScan,
                  icon: const Icon(Icons.qr_code_2),
                  label: Text(l10n.stockCountScanBatch),
                ),
              ],
            ),
      body: Column(
        children: [
          StockCountSummaryHeader(
            session: widget.session,
            activeFilter: widget.filter,
            onFilterSelected: (f) => context.read<StockCountDetailBloc>().add(
              StockCountFilterChanged(f),
            ),
          ),
          if (!widget.session.isCompleted)
            AnimatedSize(
              duration: AppDurations.fast,
              child: widget.inlineScannerOpen
                  ? SizedBox(
                      height: 210,
                      child: AppBarcodeScannerView(
                        config: const BarcodeScanConfig(
                          autoCloseOnDetect: false,
                          enableZoom: false,
                          allowGalleryPick: false,
                        ),
                        onDetect: (result) {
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
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        hint: l10n.stockCountSearchHint,
                        onChanged: (value) => context
                            .read<StockCountDetailBloc>()
                            .add(StockCountSearchChanged(value)),
                        onClear: () => context.read<StockCountDetailBloc>().add(
                          const StockCountSearchChanged(''),
                        ),
                      ),
                    ),
                    if (!widget.session.isCompleted) ...[
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filled(
                        onPressed: widget.onSingleScan,
                        tooltip: l10n.stockCountScanSingle,
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                      ),
                    ],
                  ],
                ),
                if (!widget.session.isCompleted) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppSelector<StockCountUnitLevel>(
                    value: widget.activeUnit,
                    prefixIcon: FontAwesomeIcons.cubes,
                    items: StockCountUnitLevel.values,
                    itemLabel: (u) => switch (u) {
                      StockCountUnitLevel.main => l10n.stockCountMainQty,
                      StockCountUnitLevel.sub => l10n.stockCountSubQty,
                      StockCountUnitLevel.analytical =>
                        l10n.stockCountAnalyticalQty,
                    },
                    onChanged: (unit) {
                      if (unit != null) {
                        context.read<StockCountDetailBloc>().add(
                          StockCountActiveUnitChanged(unit),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: widget.items.isEmpty
                ? AppEmptyView(
                    icon: FontAwesomeIcons.boxOpen,
                    title: l10n.stockCountEmptyItems,
                    message: l10n.stockCountEmptySessionsHint,
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      140,
                    ),
                    itemCount:
                        widget.items.length + (widget.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= widget.items.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.lg,
                          ),
                          child: Center(child: AppLoading()),
                        );
                      }
                      final item = widget.items[index];
                      return RepaintBoundary(
                        key: ValueKey(item.id),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: StockCountItemTile(
                            item: item,
                            isReadOnly: widget.session.isCompleted,
                            isHighlighted: item.id == widget.lastScannedItemId,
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
                            onMatchExpected: () => context
                                .read<StockCountDetailBloc>()
                                .add(StockCountItemMatchedExpected(item.id)),
                            onEdit: () => _openQuickEditSheet(context, item),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openQuickEditSheet(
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
        ),
      );
    }
  }
}

class _AddItemDialog extends StatefulWidget {
  const _AddItemDialog({
    required this.sessionId,
    required this.initialBarcode,
  });

  final String sessionId;
  final String initialBarcode;

  @override
  State<_AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<_AddItemDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _subFactorCtrl;
  late final TextEditingController _analyticalFactorCtrl;
  late final TextEditingController _expectedMainCtrl;
  late final TextEditingController _countedMainCtrl;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _skuCtrl = TextEditingController(text: widget.initialBarcode);
    _barcodeCtrl = TextEditingController(text: widget.initialBarcode);
    _subFactorCtrl = TextEditingController(text: '1');
    _analyticalFactorCtrl = TextEditingController(text: '1');
    _expectedMainCtrl = TextEditingController(text: '0');
    _countedMainCtrl = TextEditingController(
      text: widget.initialBarcode.isNotEmpty ? '1' : '0',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _subFactorCtrl.dispose();
    _analyticalFactorCtrl.dispose();
    _expectedMainCtrl.dispose();
    _countedMainCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.stockCountAddItem),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: _nameCtrl,
                label: l10n.stockCountItemName,
                validator: (v) => (v == null || v.trim().isEmpty) ? '*' : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _skuCtrl,
                label: l10n.stockCountItemSku,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _barcodeCtrl,
                label: l10n.stockCountItemBarcode,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _subFactorCtrl,
                      keyboardType: TextInputType.number,
                      label: l10n.stockCountSubFactor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _analyticalFactorCtrl,
                      keyboardType: TextInputType.number,
                      label: l10n.stockCountAnalyticalFactor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _expectedMainCtrl,
                      keyboardType: TextInputType.number,
                      label: l10n.stockCountExpectedQty,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _countedMainCtrl,
                      keyboardType: TextInputType.number,
                      label: l10n.stockCountMainQty,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              final counted = int.tryParse(_countedMainCtrl.text.trim()) ?? 0;
              final sf = (int.tryParse(_subFactorCtrl.text.trim()) ?? 1).clamp(
                1,
                1 << 20,
              );
              final af = (int.tryParse(_analyticalFactorCtrl.text.trim()) ?? 1)
                  .clamp(
                    1,
                    1 << 20,
                  );
              Navigator.of(context).pop(
                StockCountItemInput(
                  sessionId: widget.sessionId,
                  sku: _skuCtrl.text.trim().isEmpty
                      ? _barcodeCtrl.text.trim()
                      : _skuCtrl.text.trim(),
                  barcode: _barcodeCtrl.text.trim().isEmpty
                      ? _skuCtrl.text.trim()
                      : _barcodeCtrl.text.trim(),
                  name: _nameCtrl.text.trim(),
                  subUnitFactor: sf,
                  analyticalUnitFactor: af,
                  expectedMainQty:
                      int.tryParse(_expectedMainCtrl.text.trim()) ?? 0,
                  countedMainQty: counted,
                  isCounted: counted > 0 || widget.initialBarcode.isNotEmpty,
                ),
              );
            }
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
