import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../domain/entities/stock_count_item.dart';

/// Bottom sheet allowing the user to search session items and link an unknown
/// barcode to an existing item.
class StockLinkBarcodeSheet extends StatefulWidget {
  const StockLinkBarcodeSheet({
    super.key,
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
  State<StockLinkBarcodeSheet> createState() => _StockLinkBarcodeSheetState();
}

class _StockLinkBarcodeSheetState extends State<StockLinkBarcodeSheet> {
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
