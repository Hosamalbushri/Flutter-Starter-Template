import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';
import '../../domain/entities/stock_quantity_breakdown.dart';
import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_event.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';
import 'quick_count_bottom_sheet.dart';

/// Shared UI actions used across both session and quick-count screens to avoid
/// duplicating BLoC dispatch and dialog flows.
abstract final class StockCountSessionActions {
  static Future<void> openEditSheet(
    BuildContext context,
    StockCountItem item,
  ) async {
    final bloc = context.read<StockCountDetailBloc>();
    final state = bloc.state;
    final activeUnit = state is StockCountDetailLoaded
        ? state.activeUnit
        : StockCountUnitLevel.main;
    final isBlindMode =
        state is StockCountDetailLoaded && state.session.isBlindCount;
    final result = await QuickCountBottomSheet.show(
      context,
      item: item,
      activeUnit: activeUnit,
      isBlindMode: isBlindMode,
    );
    if (result != null && context.mounted) {
      bloc.add(
        StockCountItemQtyUpdated(
          itemId: item.id,
          mainQty: result.main,
          subQty: result.sub,
          analyticalQty: result.analytical,
          notes: result.notes,
        ),
      );
    }
  }

  static Future<void> confirmFinalize(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: l10n.stockCountFinalize,
      message: l10n.stockCountFinalizeConfirm,
      confirmLabel: l10n.stockCountFinalize,
      cancelLabel: l10n.commonCancel,
    );
    if (confirmed && context.mounted) {
      context.read<StockCountDetailBloc>().add(
        const StockCountSessionFinalized(),
      );
    }
  }

  static void adjustItem(
    BuildContext context,
    StockCountItem item,
    StockCountUnitLevel unit,
    int delta,
  ) {
    final next = item.countedBreakdown.addToLevel(
      delta,
      unit,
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
  }
}
