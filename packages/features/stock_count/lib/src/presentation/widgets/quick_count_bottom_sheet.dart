import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';

/// Fast finger-friendly bottom sheet for editing 3-tier stock quantities with
/// quick increment shortcuts and 1-tap book matching.
class QuickCountBottomSheet extends StatefulWidget {
  const QuickCountBottomSheet({
    super.key,
    required this.item,
    required this.activeUnit,
  });

  final StockCountItem item;
  final StockCountUnitLevel activeUnit;

  static Future<StockQuantityBreakdown?> show(
    BuildContext context, {
    required StockCountItem item,
    required StockCountUnitLevel activeUnit,
  }) {
    return showModalBottomSheet<StockQuantityBreakdown>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => QuickCountBottomSheet(
        item: item,
        activeUnit: activeUnit,
      ),
    );
  }

  @override
  State<QuickCountBottomSheet> createState() => _QuickCountBottomSheetState();
}

class _QuickCountBottomSheetState extends State<QuickCountBottomSheet> {
  late final TextEditingController _mainCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _analyticalCtrl;
  late StockCountUnitLevel _selectedUnit;

  @override
  void initState() {
    super.initState();
    _selectedUnit = widget.activeUnit;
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

  StockQuantityBreakdown _rawBreakdown() {
    final main = (int.tryParse(_mainCtrl.text.trim()) ?? 0).clamp(0, 1 << 20);
    final sub = (int.tryParse(_subCtrl.text.trim()) ?? 0).clamp(0, 1 << 20);
    final analytical = (int.tryParse(_analyticalCtrl.text.trim()) ?? 0).clamp(
      0,
      1 << 20,
    );
    return StockQuantityBreakdown(main: main, sub: sub, analytical: analytical);
  }

  StockQuantityBreakdown _normalized() => _rawBreakdown().normalize(
    subFactor: widget.item.subUnitFactor,
    analyticalFactor: widget.item.analyticalUnitFactor,
  );

  void _applyBreakdown(StockQuantityBreakdown b) {
    _mainCtrl.text = '${b.main}';
    _subCtrl.text = '${b.sub}';
    _analyticalCtrl.text = '${b.analytical}';
    setState(() {});
  }

  void _addShortcut(int delta) {
    final next = _rawBreakdown().addToLevel(
      delta,
      _selectedUnit,
      subFactor: widget.item.subUnitFactor,
      analyticalFactor: widget.item.analyticalUnitFactor,
    );
    _applyBreakdown(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final preview = _normalized();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${l10n.stockCountExpectedQty}: '
                        '${widget.item.expectedBreakdown.formatCompact()}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      _applyBreakdown(widget.item.expectedBreakdown),
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: Text(l10n.stockCountMatchExpected),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                _ShortcutChip(label: '+1', onTap: () => _addShortcut(1)),
                const SizedBox(width: AppSpacing.xs),
                _ShortcutChip(label: '+5', onTap: () => _addShortcut(5)),
                const SizedBox(width: AppSpacing.xs),
                _ShortcutChip(label: '+10', onTap: () => _addShortcut(10)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () =>
                      _applyBreakdown(const StockQuantityBreakdown()),
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l10n.stockCountResetZero),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _TierStepperRow(
              label: l10n.stockCountMainQty,
              controller: _mainCtrl,
              selected: _selectedUnit == StockCountUnitLevel.main,
              onSelect: () =>
                  setState(() => _selectedUnit = StockCountUnitLevel.main),
              onDelta: (d) {
                final next = _rawBreakdown().addToLevel(
                  d,
                  StockCountUnitLevel.main,
                  subFactor: widget.item.subUnitFactor,
                  analyticalFactor: widget.item.analyticalUnitFactor,
                );
                _applyBreakdown(next);
              },
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            _TierStepperRow(
              label: '${l10n.stockCountSubQty} (×${widget.item.subUnitFactor})',
              controller: _subCtrl,
              selected: _selectedUnit == StockCountUnitLevel.sub,
              onSelect: () =>
                  setState(() => _selectedUnit = StockCountUnitLevel.sub),
              onDelta: (d) {
                final next = _rawBreakdown().addToLevel(
                  d,
                  StockCountUnitLevel.sub,
                  subFactor: widget.item.subUnitFactor,
                  analyticalFactor: widget.item.analyticalUnitFactor,
                );
                _applyBreakdown(next);
              },
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            _TierStepperRow(
              label:
                  '${l10n.stockCountAnalyticalQty} '
                  '(×${widget.item.analyticalUnitFactor})',
              controller: _analyticalCtrl,
              selected: _selectedUnit == StockCountUnitLevel.analytical,
              onSelect: () => setState(
                () => _selectedUnit = StockCountUnitLevel.analytical,
              ),
              onDelta: (d) {
                final next = _rawBreakdown().addToLevel(
                  d,
                  StockCountUnitLevel.analytical,
                  subFactor: widget.item.subUnitFactor,
                  analyticalFactor: widget.item.analyticalUnitFactor,
                );
                _applyBreakdown(next);
              },
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                l10n.stockCountNormalizedPreview(
                  preview.main,
                  preview.sub,
                  preview.analytical,
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(preview),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(l10n.commonSave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutChip extends StatelessWidget {
  const _ShortcutChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _TierStepperRow extends StatelessWidget {
  const _TierStepperRow({
    required this.label,
    required this.controller,
    required this.selected,
    required this.onSelect,
    required this.onDelta,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final bool selected;
  final VoidCallback onSelect;
  final ValueChanged<int> onDelta;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onSelect,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: controller,
                keyboardType: TextInputType.number,
                label: label,
                onTap: onSelect,
                onChanged: (_) => onChanged(),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton.filledTonal(
              onPressed: () => onDelta(-1),
              icon: const Icon(Icons.remove_rounded),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filledTonal(
              onPressed: () => onDelta(1),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
