import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../bloc/stock_count_detail/stock_count_detail_bloc.dart';
import '../bloc/stock_count_detail/stock_count_detail_state.dart';

/// Single-tap FAB that toggles the same-page inline barcode scanner, paired
/// with an optional jump-to-next-uncounted button while scrolling.
class StockScanSpeedDialFab extends StatelessWidget {
  const StockScanSpeedDialFab({
    super.key,
    required this.showJumpNotifier,
    required this.isInlineScannerOpen,
    required this.onToggleInlineScanner,
    required this.onJumpUncounted,
  });

  final ValueNotifier<bool> showJumpNotifier;
  final bool isInlineScannerOpen;
  final VoidCallback onToggleInlineScanner;
  final VoidCallback onJumpUncounted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: showJumpNotifier,
          builder: (context, showJump, _) {
            if (!showJump) return const SizedBox.shrink();
            return BlocSelector<
              StockCountDetailBloc,
              StockCountDetailState,
              bool
            >(
              selector: (state) =>
                  state is StockCountDetailLoaded &&
                  state.items.any((i) => !i.isCounted),
              builder: (context, hasUncounted) {
                if (!hasUncounted) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: FloatingActionButton.small(
                    heroTag: 'stock_jump_uncounted',
                    tooltip: l10n.stockCountJumpUncounted,
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    onPressed: onJumpUncounted,
                    child: const FaIcon(
                      FontAwesomeIcons.forwardStep,
                      size: AppIconSize.sm,
                    ),
                  ),
                );
              },
            );
          },
        ),
        FloatingActionButton(
          heroTag: 'stock_inline_scanner_fab',
          tooltip: l10n.stockCountInlineScanner,
          onPressed: () {
            HapticFeedback.selectionClick();
            onToggleInlineScanner();
          },
          child: AnimatedSwitcher(
            duration: AppDurations.fast,
            child: FaIcon(
              isInlineScannerOpen
                  ? FontAwesomeIcons.xmark
                  : FontAwesomeIcons.barcode,
              key: ValueKey(isInlineScannerOpen),
              size: AppIconSize.md,
            ),
          ),
        ),
      ],
    );
  }
}
