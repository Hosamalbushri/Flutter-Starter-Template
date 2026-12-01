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

  int get _totalCount => _items.fold(0, (sum, item) => sum + item.quantity);

  void _onDetect(BarcodeScanResult result) {
    setState(() {
      final index = _items.indexWhere((i) => i.rawValue == result.rawValue);
      if (index >= 0) {
        final existing = _items[index];
        _items[index] = existing.copyWith(
          quantity: existing.quantity + 1,
          scannedAt: result.scannedAt,
        );
      } else {
        _items.insert(
          0,
          BarcodeBatchItem(
            rawValue: result.rawValue,
            format: result.format,
            scannedAt: result.scannedAt,
          ),
        );
      }
    });
  }

  void _updateQuantity(int index, int delta) {
    setState(() {
      final next = _items[index].quantity + delta;
      if (next <= 0) {
        _items.removeAt(index);
      } else {
        _items[index] = _items[index].copyWith(quantity: next);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.config.title ??
              l10n?.barcodeQrBatchScannerTitle ??
              'Batch Scan',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilledButton(
              onPressed: _items.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(
                      List<BarcodeBatchItem>.unmodifiable(_items),
                    ),
              child: Text(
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
            flex: 3,
            child: AppBarcodeScannerView(
              config: widget.config,
              onDetect: _onDetect,
            ),
          ),
          Expanded(
            flex: 2,
            child: _items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        l10n?.barcodeQrBatchEmptyHint ??
                            'Scan codes continuously to add them to the list.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return ListTile(
                        dense: true,
                        title: Text(
                          item.rawValue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(item.format?.label ?? ''),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => _updateQuantity(index, -1),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text(
                              '${item.quantity}',
                              style: theme.textTheme.titleSmall,
                            ),
                            IconButton(
                              onPressed: () => _updateQuantity(index, 1),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
