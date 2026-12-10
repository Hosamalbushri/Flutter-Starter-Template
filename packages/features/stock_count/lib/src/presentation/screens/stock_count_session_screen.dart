import 'package:app_ui/app_ui.dart';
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
import '../../locator.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import '../widgets/stock_count_export_helper.dart';
import '../widgets/stock_count_item_tile.dart';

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
            :final searchQuery,
            :final filter,
          ) =>
            _LoadedScaffold(
              session: session,
              items: items,
              searchQuery: searchQuery,
              filter: filter,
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

class _LoadedScaffold extends StatelessWidget {
  const _LoadedScaffold({
    required this.session,
    required this.items,
    required this.searchQuery,
    required this.filter,
    required this.onAddItem,
    required this.onImport,
    required this.onSingleScan,
    required this.onBatchScan,
  });

  final StockCountSession session;
  final List<StockCountItem> items;
  final String searchQuery;
  final StockCountFilter filter;
  final VoidCallback onAddItem;
  final VoidCallback onImport;
  final VoidCallback onSingleScan;
  final VoidCallback onBatchScan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filtered = filterStockCountItems(
      items,
      filter: filter,
      query: searchQuery,
    );

    return AppScaffold(
      title: session.title,
      padding: EdgeInsets.zero,
      actions: [
        IconButton(
          icon: const Icon(Icons.upload_file_outlined),
          tooltip: l10n.stockCountImportItems,
          onPressed: session.isCompleted ? null : onImport,
        ),
        IconButton(
          icon: const Icon(Icons.print_outlined),
          tooltip: l10n.stockCountExportPdf,
          onPressed: () => StockCountExportHelper.openPreview(
            context,
            session: session,
            items: items,
          ),
        ),
        if (!session.isCompleted)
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
      floatingActionButton: session.isCompleted
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.small(
                  heroTag: 'stock_add_item',
                  onPressed: onAddItem,
                  tooltip: l10n.stockCountAddItem,
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: AppSpacing.sm),
                FloatingActionButton.small(
                  heroTag: 'stock_batch_scan',
                  onPressed: onBatchScan,
                  tooltip: l10n.stockCountScanBatch,
                  child: const Icon(Icons.qr_code_2),
                ),
                const SizedBox(height: AppSpacing.sm),
                FloatingActionButton.extended(
                  heroTag: 'stock_single_scan',
                  onPressed: onSingleScan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l10n.stockCountScanSingle),
                ),
              ],
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: AppSearchField(
              hint: l10n.stockCountSearchHint,
              onChanged: (value) => context.read<StockCountDetailBloc>().add(
                StockCountSearchChanged(value),
              ),
              onClear: () => context.read<StockCountDetailBloc>().add(
                const StockCountSearchChanged(''),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                _FilterChip(
                  label: l10n.stockCountFilterAll,
                  selected: filter == StockCountFilter.all,
                  onTap: () => context.read<StockCountDetailBloc>().add(
                    const StockCountFilterChanged(StockCountFilter.all),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _FilterChip(
                  label: l10n.stockCountFilterMatched,
                  selected: filter == StockCountFilter.matched,
                  onTap: () => context.read<StockCountDetailBloc>().add(
                    const StockCountFilterChanged(StockCountFilter.matched),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _FilterChip(
                  label: l10n.stockCountFilterVariance,
                  selected: filter == StockCountFilter.variance,
                  onTap: () => context.read<StockCountDetailBloc>().add(
                    const StockCountFilterChanged(StockCountFilter.variance),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _FilterChip(
                  label: l10n.stockCountFilterUncounted,
                  selected: filter == StockCountFilter.uncounted,
                  onTap: () => context.read<StockCountDetailBloc>().add(
                    const StockCountFilterChanged(StockCountFilter.uncounted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: filtered.isEmpty
                ? AppEmptyView(
                    icon: FontAwesomeIcons.boxOpen,
                    title: l10n.stockCountEmptyItems,
                    message: l10n.stockCountEmptySessionsHint,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      160,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return StockCountItemTile(
                        item: item,
                        isReadOnly: session.isCompleted,
                        onIncrement: () =>
                            context.read<StockCountDetailBloc>().add(
                              StockCountItemQtyUpdated(
                                itemId: item.id,
                                mainQty: item.countedBreakdown.main + 1,
                                subQty: item.countedBreakdown.sub,
                                analyticalQty:
                                    item.countedBreakdown.analytical,
                              ),
                            ),
                        onDecrement: () =>
                            context.read<StockCountDetailBloc>().add(
                              StockCountItemQtyUpdated(
                                itemId: item.id,
                                mainQty: (item.countedBreakdown.main - 1).clamp(
                                  0,
                                  1 << 30,
                                ),
                                subQty: item.countedBreakdown.sub,
                                analyticalQty:
                                    item.countedBreakdown.analytical,
                              ),
                            ),
                        onEdit: () => _editItemQty(context, item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _editItemQty(BuildContext context, StockCountItem item) async {
    final result = await showDialog<StockQuantityBreakdown>(
      context: context,
      builder: (_) => _EditItemQtyDialog(item: item),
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
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? '*' : null,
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
              final af =
                  (int.tryParse(_analyticalFactorCtrl.text.trim()) ?? 1).clamp(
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

class _EditItemQtyDialog extends StatefulWidget {
  const _EditItemQtyDialog({required this.item});

  final StockCountItem item;

  @override
  State<_EditItemQtyDialog> createState() => _EditItemQtyDialogState();
}

class _EditItemQtyDialogState extends State<_EditItemQtyDialog> {
  late final TextEditingController _mainCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _analyticalCtrl;

  @override
  void initState() {
    super.initState();
    _mainCtrl = TextEditingController(
      text: widget.item.countedBreakdown.main.toString(),
    );
    _subCtrl = TextEditingController(
      text: widget.item.countedBreakdown.sub.toString(),
    );
    _analyticalCtrl = TextEditingController(
      text: widget.item.countedBreakdown.analytical.toString(),
    );
  }

  @override
  void dispose() {
    _mainCtrl.dispose();
    _subCtrl.dispose();
    _analyticalCtrl.dispose();
    super.dispose();
  }

  StockQuantityBreakdown _currentNormalized() {
    final main = (int.tryParse(_mainCtrl.text.trim()) ?? 0).clamp(0, 1 << 20);
    final sub = (int.tryParse(_subCtrl.text.trim()) ?? 0).clamp(0, 1 << 20);
    final analytical = (int.tryParse(_analyticalCtrl.text.trim()) ?? 0).clamp(
      0,
      1 << 20,
    );
    return StockQuantityBreakdown(
      main: main,
      sub: sub,
      analytical: analytical,
    ).normalize(
      subFactor: widget.item.subUnitFactor,
      analyticalFactor: widget.item.analyticalUnitFactor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final preview = _currentNormalized();

    return AlertDialog(
      title: Text(widget.item.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.item.subUnitFactor > 1 ||
                widget.item.analyticalUnitFactor > 1) ...[
              Text(
                '${l10n.stockCountSubFactor}: ${widget.item.subUnitFactor} · '
                '${l10n.stockCountAnalyticalFactor}: '
                '${widget.item.analyticalUnitFactor}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            AppTextField(
              controller: _mainCtrl,
              keyboardType: TextInputType.number,
              label: l10n.stockCountMainQty,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _subCtrl,
              keyboardType: TextInputType.number,
              label: l10n.stockCountSubQty,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _analyticalCtrl,
              keyboardType: TextInputType.number,
              label: l10n.stockCountAnalyticalQty,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.stockCountNormalizedPreview(
                preview.main,
                preview.sub,
                preview.analytical,
              ),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_currentNormalized()),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}
