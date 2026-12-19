import 'package:app_ui/app_ui.dart';
import 'package:barcode_qr/barcode_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../domain/entities/stock_count_item.dart';

/// Bottom sheet for manually adding a new item (with optional UOM factors and
/// barcode scan) to a stock count session.
class StockAddItemSheet extends StatefulWidget {
  const StockAddItemSheet({
    super.key,
    required this.sessionId,
    this.initialBarcode = '',
  });

  final String sessionId;
  final String initialBarcode;

  @override
  State<StockAddItemSheet> createState() => _StockAddItemSheetState();
}

class _StockAddItemSheetState extends State<StockAddItemSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  late final TextEditingController _barcodeCtrl;
  final _unitCtrl = TextEditingController(text: 'pcs');
  final _subFactorCtrl = TextEditingController(text: '1');
  final _analyticalFactorCtrl = TextEditingController(text: '1');
  late final TextEditingController _countedMainCtrl;
  final _countedSubCtrl = TextEditingController(text: '0');
  final _countedAnalyticalCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();

  int get _subFactor =>
      (int.tryParse(_subFactorCtrl.text.trim()) ?? 1).clamp(1, 100000);

  int get _analyticalFactor =>
      (int.tryParse(_analyticalFactorCtrl.text.trim()) ?? 1).clamp(1, 100000);

  @override
  void initState() {
    super.initState();
    _barcodeCtrl = TextEditingController(text: widget.initialBarcode);
    _skuCtrl.text = widget.initialBarcode;
    _countedMainCtrl = TextEditingController(
      text: widget.initialBarcode.isNotEmpty ? '1' : '0',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _unitCtrl.dispose();
    _subFactorCtrl.dispose();
    _analyticalFactorCtrl.dispose();
    _countedMainCtrl.dispose();
    _countedSubCtrl.dispose();
    _countedAnalyticalCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final result = await BarcodeScannerHelper.openScanner(context);
    if (result == null || !mounted) return;
    await HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() {
      _barcodeCtrl.text = result.rawValue;
      if (_skuCtrl.text.trim().isEmpty) {
        _skuCtrl.text = result.rawValue;
      }
    });
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final barcode = _barcodeCtrl.text.trim();
    final unit = _unitCtrl.text.trim().isEmpty ? 'pcs' : _unitCtrl.text.trim();
    final subFactor = _subFactor;
    final analyticalFactor = _analyticalFactor;
    final countedMain = (int.tryParse(_countedMainCtrl.text.trim()) ?? 0).clamp(
      0,
      1 << 30,
    );
    final countedSub = subFactor > 1
        ? (int.tryParse(_countedSubCtrl.text.trim()) ?? 0).clamp(0, 1 << 30)
        : 0;
    final countedAnalytical = analyticalFactor > 1
        ? (int.tryParse(_countedAnalyticalCtrl.text.trim()) ?? 0).clamp(
            0,
            1 << 30,
          )
        : 0;
    final hasCount = countedMain > 0 || countedSub > 0 || countedAnalytical > 0;

    Navigator.of(context).pop(
      StockCountItemInput(
        sessionId: widget.sessionId,
        sku: sku.isEmpty ? barcode : sku,
        barcode: barcode.isEmpty ? sku : barcode,
        name: name,
        unit: unit,
        subUnitFactor: subFactor,
        analyticalUnitFactor: analyticalFactor,
        countedMainQty: countedMain,
        countedSubQty: countedSub,
        countedAnalyticalQty: countedAnalytical,
        isCounted: hasCount,
        notes: _notesCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final hasSub = _subFactor > 1;
    final hasAnalytical = _analyticalFactor > 1;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.stockCountAddItem, style: context.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _nameCtrl,
              label: l10n.stockCountItemName,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.stockCountItemRequiredFields
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _skuCtrl,
                    label: l10n.stockCountItemSku,
                    textInputAction: TextInputAction.next,
                    validator: (_) {
                      if (_skuCtrl.text.trim().isEmpty &&
                          _barcodeCtrl.text.trim().isEmpty) {
                        return l10n.stockCountItemRequiredFields;
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _unitCtrl,
                    label: isRtl ? 'الوحدة' : 'Unit',
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _barcodeCtrl,
              label: l10n.stockCountItemBarcode,
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                onPressed: _scanBarcode,
                tooltip: l10n.stockCountScanSingle,
                constraints: const BoxConstraints(
                  minWidth: kMinInteractiveDimension,
                  minHeight: kMinInteractiveDimension,
                ),
                icon: const FaIcon(
                  FontAwesomeIcons.barcode,
                  size: AppIconSize.md,
                ),
              ),
              validator: (_) {
                if (_skuCtrl.text.trim().isEmpty &&
                    _barcodeCtrl.text.trim().isEmpty) {
                  return l10n.stockCountItemRequiredFields;
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _subFactorCtrl,
                    label: l10n.stockCountSubFactor,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _analyticalFactorCtrl,
                    label: l10n.stockCountAnalyticalFactor,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.stockCountCountedQty,
              style: context.textTheme.labelMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _countedMainCtrl,
                    label: l10n.stockCountMainQty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: hasSub || hasAnalytical
                        ? TextInputAction.next
                        : TextInputAction.done,
                  ),
                ),
                if (hasSub) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _countedSubCtrl,
                      label: l10n.stockCountSubQty,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textInputAction: hasAnalytical
                          ? TextInputAction.next
                          : TextInputAction.done,
                    ),
                  ),
                ],
                if (hasAnalytical) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _countedAnalyticalCtrl,
                      label: l10n.stockCountAnalyticalQty,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _notesCtrl,
              label: l10n.stockCountNotesHint,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.lg),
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
                  child: AppButton(
                    label: l10n.stockCountAddItem,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
