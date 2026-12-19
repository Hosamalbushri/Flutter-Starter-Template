import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../models/barcode_qr_models.dart';
import 'app_barcode_scanner_view.dart';

/// Full-screen continuous batch scanner for inventory, POS, and multi-item
/// workflows. Accumulates scanned codes with editable quantities and returns
/// the confirmed list on completion.
class AppBarcodeBatchScannerScreen extends StatefulWidget {
  const AppBarcodeBatchScannerScreen({
    super.key,
    this.config = const BarcodeScanConfig(autoCloseOnDetect: false),
  });

  final BarcodeScanConfig config;

  @override
  State<AppBarcodeBatchScannerScreen> createState() =>
      _AppBarcodeBatchScannerScreenState();
}

class _AppBarcodeBatchScannerScreenState
    extends State<AppBarcodeBatchScannerScreen> {
  final List<BarcodeBatchItem> _items = [];
  final Map<String, int> _indexByCode = <String, int>{};
  int _totalCount = 0;

  void _onDetect(BarcodeScanResult result) {
    setState(() {
      final index = _indexByCode[result.rawValue];
      if (index != null) {
        final existing = _items[index];
        _items[index] = existing.copyWith(
          quantity: existing.quantity + 1,
          scannedAt: result.scannedAt,
        );
      } else {
        _indexByCode[result.rawValue] = _items.length;
        _items.add(
          BarcodeBatchItem(
            rawValue: result.rawValue,
            format: result.format,
            scannedAt: result.scannedAt,
          ),
        );
      }
      _totalCount++;
    });
  }

  void _updateQuantity(int displayIndex, int delta) {
    final index = _items.length - 1 - displayIndex;
    setState(() {
      final existing = _items[index];
      final next = existing.quantity + delta;
      if (next <= 0) {
        _totalCount -= existing.quantity;
        if (_totalCount < 0) _totalCount = 0;
        _items.removeAt(index);
        _indexByCode.clear();
        for (var i = 0; i < _items.length; i++) {
          _indexByCode[_items[i].rawValue] = i;
        }
      } else {
        _totalCount += delta;
        if (_totalCount < 0) _totalCount = 0;
        _items[index] = existing.copyWith(quantity: next);
      }
    });
  }

  void _clearAll() {
    setState(() {
      _items.clear();
      _indexByCode.clear();
      _totalCount = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final latestItem = _items.isNotEmpty ? _items.last : null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.config.title ??
              l10n?.barcodeQrBatchScannerTitle ??
              'Batch Scan',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: FilledButton.icon(
              onPressed: _items.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(
                      List<BarcodeBatchItem>.unmodifiable(_items.reversed),
                    ),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: Text(
                l10n?.barcodeQrBatchDoneAction(_totalCount) ??
                    'Done ($_totalCount)',
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                AppBarcodeScannerView(
                  config: widget.config,
                  onDetect: _onDetect,
                ),
                if (latestItem != null)
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: context.semanticColors.success.withValues(
                            alpha: 0.9,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                '${latestItem.rawValue} (×${latestItem.quantity})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.sm,
                      AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text(
                            '${_items.length} / $_totalCount',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (_items.isNotEmpty)
                          IconButton(
                            onPressed: _clearAll,
                            icon: const Icon(Icons.delete_sweep_outlined),
                            color: scheme.error,
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _items.isEmpty
                        ? AppEmptyView(
                            message:
                                l10n?.barcodeQrBatchEmptyHint ??
                                'Scan codes continuously to add them to the list.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: _items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (context, index) {
                              final item = _items[_items.length - 1 - index];
                              return AppCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.rawValue,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                          if (item.format != null) ...[
                                            const SizedBox(
                                              height: AppSpacing.xxs,
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: AppSpacing.xs,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: scheme
                                                    .surfaceContainerHighest,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadius.xs,
                                                    ),
                                              ),
                                              child: Text(
                                                item.format!.label,
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: scheme.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.full,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            onPressed: () =>
                                                _updateQuantity(index, -1),
                                            icon: const Icon(
                                              Icons.remove_rounded,
                                              size: 18,
                                            ),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.xs,
                                            ),
                                            child: Text(
                                              '${item.quantity}',
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                _updateQuantity(index, 1),
                                            icon: const Icon(
                                              Icons.add_rounded,
                                              size: 18,
                                            ),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
