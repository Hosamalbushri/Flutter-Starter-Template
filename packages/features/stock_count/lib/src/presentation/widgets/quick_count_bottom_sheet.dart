import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import 'stock_unit_breakdown_view.dart';

@immutable
class QuickCountResult {
  const QuickCountResult({
    required this.main,
    required this.sub,
    required this.analytical,
    this.notes,
  });

  final int main;
  final int sub;
  final int analytical;
  final String? notes;
}

/// POS-style thumb-zone bottom sheet with custom 3×4 numeric keypad,
/// 3-tier packaging switcher, quick increment chips, and toggleable notes.
class QuickCountBottomSheet extends StatefulWidget {
  const QuickCountBottomSheet({
    super.key,
    required this.item,
    required this.activeUnit,
    this.isBlindMode = false,
  });

  final StockCountItem item;
  final StockCountUnitLevel activeUnit;
  final bool isBlindMode;

  static Future<QuickCountResult?> show(
    BuildContext context, {
    required StockCountItem item,
    required StockCountUnitLevel activeUnit,
    bool isBlindMode = false,
  }) {
    return showModalBottomSheet<QuickCountResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => QuickCountBottomSheet(
        item: item,
        activeUnit: activeUnit,
        isBlindMode: isBlindMode,
      ),
    );
  }

  @override
  State<QuickCountBottomSheet> createState() => _QuickCountBottomSheetState();
}

class _QuickCountBottomSheetState extends State<QuickCountBottomSheet> {
  late int _main;
  late int _sub;
  late int _analytical;
  late StockCountUnitLevel _selectedUnit;
  late final TextEditingController _notesCtrl;
  bool _showNotes = false;
  bool _replaceOnNextDigit = true;

  @override
  void initState() {
    super.initState();
    _selectedUnit = widget.activeUnit;
    _main = widget.item.countedBreakdown.main;
    _sub = widget.item.countedBreakdown.sub;
    _analytical = widget.item.countedBreakdown.analytical;
    _notesCtrl = TextEditingController(text: widget.item.notes);
    _showNotes = widget.item.notes.isNotEmpty;
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  int get _activeValue => switch (_selectedUnit) {
    StockCountUnitLevel.main => _main,
    StockCountUnitLevel.sub => _sub,
    StockCountUnitLevel.analytical => _analytical,
  };

  void _setActiveValue(int value) {
    final clamped = value.clamp(0, 999999);
    setState(() {
      switch (_selectedUnit) {
        case StockCountUnitLevel.main:
          _main = clamped;
        case StockCountUnitLevel.sub:
          _sub = clamped;
        case StockCountUnitLevel.analytical:
          _analytical = clamped;
      }
    });
  }

  void _onDigit(int digit) {
    HapticFeedback.selectionClick();
    if (_replaceOnNextDigit) {
      _replaceOnNextDigit = false;
      _setActiveValue(digit);
    } else {
      _setActiveValue((_activeValue * 10) + digit);
    }
  }

  void _onBackspace() {
    HapticFeedback.selectionClick();
    _replaceOnNextDigit = false;
    _setActiveValue(_activeValue ~/ 10);
  }

  void _onClearTier() {
    HapticFeedback.lightImpact();
    _replaceOnNextDigit = true;
    _setActiveValue(0);
  }

  void _addDelta(int delta) {
    HapticFeedback.lightImpact();
    _replaceOnNextDigit = false;
    final next =
        StockQuantityBreakdown(
          main: _main,
          sub: _sub,
          analytical: _analytical,
        ).addToLevel(
          delta,
          _selectedUnit,
          subFactor: widget.item.subUnitFactor,
          analyticalFactor: widget.item.analyticalUnitFactor,
        );
    setState(() {
      _main = next.main;
      _sub = next.sub;
      _analytical = next.analytical;
    });
  }

  void _matchExpected() {
    if (widget.isBlindMode) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _main = widget.item.expectedBreakdown.main;
      _sub = widget.item.expectedBreakdown.sub;
      _analytical = widget.item.expectedBreakdown.analytical;
      _replaceOnNextDigit = true;
    });
  }

  void _resetZero() {
    HapticFeedback.mediumImpact();
    setState(() {
      _main = 0;
      _sub = 0;
      _analytical = 0;
      _replaceOnNextDigit = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final normalized =
        StockQuantityBreakdown(
          main: _main,
          sub: _sub,
          analytical: _analytical,
        ).normalize(
          subFactor: widget.item.subUnitFactor,
          analyticalFactor: widget.item.analyticalUnitFactor,
        );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.item.name,
                      style: context.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!widget.isBlindMode)
                      Text(
                        '${l10n.stockCountExpectedQty}: '
                        '${formatLabeledBreakdown(context, widget.item, widget.item.expectedBreakdown, includeFactors: true)}',
                        style: context.textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.stockCountNotesHint,
                constraints: const BoxConstraints(
                  minWidth: kMinInteractiveDimension,
                  minHeight: kMinInteractiveDimension,
                ),
                onPressed: () => setState(() => _showNotes = !_showNotes),
                icon: FaIcon(
                  _showNotes
                      ? FontAwesomeIcons.solidNoteSticky
                      : FontAwesomeIcons.noteSticky,
                  size: AppIconSize.md,
                  color: _showNotes ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _TierBox(
                label: l10n.stockCountMainQty,
                value: _main,
                expectedValue: widget.item.expectedBreakdown.main,
                isBlindMode: widget.isBlindMode,
                factor: 1,
                selected: _selectedUnit == StockCountUnitLevel.main,
                onTap: () => setState(() {
                  _selectedUnit = StockCountUnitLevel.main;
                  _replaceOnNextDigit = true;
                }),
              ),
              if (widget.item.hasSubUnit) ...[
                const SizedBox(width: AppSpacing.xs),
                _TierBox(
                  label: l10n.stockCountSubQty,
                  value: _sub,
                  expectedValue: widget.item.expectedBreakdown.sub,
                  isBlindMode: widget.isBlindMode,
                  factor: widget.item.subUnitFactor,
                  selected: _selectedUnit == StockCountUnitLevel.sub,
                  onTap: () => setState(() {
                    _selectedUnit = StockCountUnitLevel.sub;
                    _replaceOnNextDigit = true;
                  }),
                ),
              ],
              if (widget.item.hasAnalyticalUnit) ...[
                const SizedBox(width: AppSpacing.xs),
                _TierBox(
                  label: l10n.stockCountAnalyticalQty,
                  value: _analytical,
                  expectedValue: widget.item.expectedBreakdown.analytical,
                  isBlindMode: widget.isBlindMode,
                  factor: widget.item.analyticalUnitFactor,
                  selected: _selectedUnit == StockCountUnitLevel.analytical,
                  onTap: () => setState(() {
                    _selectedUnit = StockCountUnitLevel.analytical;
                    _replaceOnNextDigit = true;
                  }),
                ),
              ],
            ],
          ),
          if (widget.item.hasSubUnit || widget.item.hasAnalyticalUnit) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${Directionality.of(context) == TextDirection.rtl ? 'بعد التحويل: ' : 'Normalized: '}'
              '${formatLabeledBreakdown(context, widget.item, normalized)}',
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                color: scheme.primary,
              ),
            ),
          ],
          if (_showNotes) ...[
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _notesCtrl,
              label: l10n.stockCountNotesHint,
              maxLines: 2,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  label: const Text('+1'),
                  onPressed: () => _addDelta(1),
                ),
                const SizedBox(width: AppSpacing.xs),
                ActionChip(
                  label: const Text('+5'),
                  onPressed: () => _addDelta(5),
                ),
                const SizedBox(width: AppSpacing.xs),
                ActionChip(
                  label: const Text('+10'),
                  onPressed: () => _addDelta(10),
                ),
                if (!widget.isBlindMode) ...[
                  const SizedBox(width: AppSpacing.xs),
                  ActionChip(
                    label: Text(l10n.stockCountMatchExpected),
                    onPressed: _matchExpected,
                  ),
                ],
                const SizedBox(width: AppSpacing.xs),
                ActionChip(
                  label: Text(l10n.stockCountResetZero),
                  onPressed: _resetZero,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _NumericKeypad(
            onDigit: _onDigit,
            onClear: _onClearTier,
            onBackspace: _onBackspace,
          ),
          const SizedBox(height: AppSpacing.md),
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
                flex: 2,
                child: AppButton(
                  label: l10n.commonSave,
                  onPressed: () => Navigator.of(context).pop(
                    QuickCountResult(
                      main: normalized.main,
                      sub: normalized.sub,
                      analytical: normalized.analytical,
                      notes: _showNotes ? _notesCtrl.text.trim() : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TierBox extends StatelessWidget {
  const _TierBox({
    required this.label,
    required this.value,
    required this.expectedValue,
    this.isBlindMode = false,
    required this.factor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int value;
  final int expectedValue;
  final bool isBlindMode;
  final int factor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected
                  ? AppBorderWidth.emphasized
                  : AppBorderWidth.hairline,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelSmall?.copyWith(
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (factor > 1) ...[
                    const SizedBox(width: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '×$factor',
                        style: context.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? scheme.onPrimaryContainer
                              : scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '$value',
                style: context.textTheme.titleLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
              if (!isBlindMode) ...[
                const SizedBox(height: 2),
                Text(
                  '${l10n.stockCountExpectedQty}: $expectedValue',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: selected
                        ? scheme.onPrimaryContainer.withValues(alpha: 0.8)
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  const _NumericKeypad({
    required this.onDigit,
    required this.onClear,
    required this.onBackspace,
  });

  final ValueChanged<int> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final rows = [
      [1, 2, 3],
      [4, 5, 6],
      [7, 8, 9],
    ];

    Widget keyButton(
      Widget child,
      VoidCallback onTap, {
      String? semanticLabel,
    }) {
      final tile = Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: SizedBox(
              height: kMinInteractiveDimension,
              child: Center(child: child),
            ),
          ),
        ),
      );
      return Expanded(
        child: semanticLabel == null
            ? tile
            : Semantics(
                button: true,
                label: semanticLabel,
                excludeSemantics: true,
                child: tile,
              ),
      );
    }

    return Column(
      children: [
        for (final row in rows)
          Row(
            children: [
              for (final d in row)
                keyButton(
                  Text(
                    '$d',
                    style: context.textTheme.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  () => onDigit(d),
                ),
            ],
          ),
        Row(
          children: [
            keyButton(
              Text(
                'C',
                style: context.textTheme.titleMedium?.copyWith(
                  color: scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onClear,
            ),
            keyButton(
              Text(
                '0',
                style: context.textTheme.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w600,
                ),
              ),
              () => onDigit(0),
            ),
            keyButton(
              FaIcon(
                FontAwesomeIcons.deleteLeft,
                size: AppIconSize.md,
                color: scheme.onSurface,
              ),
              onBackspace,
              semanticLabel: l10n.stockCountBackspaceLabel,
            ),
          ],
        ),
      ],
    );
  }
}
