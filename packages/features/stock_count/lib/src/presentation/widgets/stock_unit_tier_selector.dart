import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_quantity_breakdown.dart';

/// Shared 3-tier packaging unit selector (`Main` / `Sub` / `Analytical`).
class StockUnitTierSelector extends StatelessWidget {
  const StockUnitTierSelector({
    super.key,
    required this.activeUnit,
    required this.onChanged,
  });

  final StockCountUnitLevel activeUnit;
  final ValueChanged<StockCountUnitLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tiers = [
      (StockCountUnitLevel.main, l10n.stockCountMainQty),
      (StockCountUnitLevel.sub, l10n.stockCountSubQty),
      (StockCountUnitLevel.analytical, l10n.stockCountAnalyticalQty),
    ];

    return Row(
      children: [
        for (var i = 0; i < tiers.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: ChoiceChip(
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Center(
                child: Text(
                  tiers[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              selected: activeUnit == tiers[i].$1,
              showCheckmark: false,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                onChanged(tiers[i].$1);
              },
            ),
          ),
        ],
      ],
    );
  }
}
