import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/barcode_history_store.dart';

/// Interactive searchable list of scanned and generated barcode/QR entries
/// backed by a [BarcodeHistoryStore].
class AppBarcodeHistoryView extends StatefulWidget {
  const AppBarcodeHistoryView({
    required this.store,
    super.key,
    this.onEntryTap,
  });

  final BarcodeHistoryStore store;
  final ValueChanged<BarcodeHistoryEntry>? onEntryTap;

  @override
  State<AppBarcodeHistoryView> createState() => _AppBarcodeHistoryViewState();
}

class _AppBarcodeHistoryViewState extends State<AppBarcodeHistoryView> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _copyEntry(BarcodeHistoryEntry entry, bool isAr) async {
    await Clipboard.setData(ClipboardData(text: entry.rawValue));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isAr ? 'تم النسخ' : 'Copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final entries = widget.store.search(_query);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: isAr ? 'بحث في السجل...' : 'Search history...',
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                if (widget.store.entries.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.xs),
                  IconButton(
                    tooltip: isAr ? 'مسح السجل' : 'Clear all',
                    onPressed: () => unawaited(widget.store.clear()),
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (entries.isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 48,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        isAr ? 'لا توجد عناصر في السجل' : 'No history entries',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final isScanned =
                        entry.source == BarcodeHistorySource.scanned;
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        side: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: ListTile(
                        onTap: widget.onEntryTap == null
                            ? null
                            : () => widget.onEntryTap!(entry),
                        leading: CircleAvatar(
                          backgroundColor: isScanned
                              ? theme.colorScheme.primaryContainer
                              : theme.colorScheme.secondaryContainer,
                          child: Icon(
                            isScanned
                                ? Icons.qr_code_scanner_rounded
                                : Icons.qr_code_2_rounded,
                            size: AppIconSize.sm,
                          ),
                        ),
                        title: Text(
                          entry.rawValue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${isScanned ? (isAr ? 'مسح' : 'Scanned') : (isAr ? 'إنشاء' : 'Generated')}'
                          '${entry.format != null ? ' • ${entry.format!.label}' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: isAr ? 'نسخ' : 'Copy',
                              icon: const Icon(
                                Icons.copy_outlined,
                                size: AppIconSize.sm,
                              ),
                              onPressed: () =>
                                  unawaited(_copyEntry(entry, isAr)),
                            ),
                            IconButton(
                              tooltip: isAr ? 'حذف' : 'Delete',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: AppIconSize.sm,
                              ),
                              onPressed: () =>
                                  unawaited(widget.store.remove(entry.id)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
