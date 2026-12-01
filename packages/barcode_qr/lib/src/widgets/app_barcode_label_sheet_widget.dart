import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/barcode_qr_models.dart';
import '../services/barcode_export_service.dart';
import 'app_barcode_view.dart';

/// Interactive studio for building, previewing, and exporting printable
/// multi-column SVG barcode/QR label sheets via
/// [BarcodeExportService.buildLabelSheetSvg].
class AppBarcodeLabelSheetWidget extends StatefulWidget {
  const AppBarcodeLabelSheetWidget({
    super.key,
    this.initialItems = const [],
  });

  final List<BarcodeLabelItem> initialItems;

  @override
  State<AppBarcodeLabelSheetWidget> createState() =>
      _AppBarcodeLabelSheetWidgetState();
}

class _AppBarcodeLabelSheetWidgetState
    extends State<AppBarcodeLabelSheetWidget> {
  final _dataController = TextEditingController();
  final _titleController = TextEditingController();
  BarcodeCodeFormat _format = BarcodeCodeFormat.code128;
  int _columns = 3;
  late final List<BarcodeLabelItem> _items;

  @override
  void initState() {
    super.initState();
    _items = List.of(widget.initialItems);
  }

  @override
  void dispose() {
    _dataController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _addItem(bool isAr) {
    final data = _dataController.text.trim();
    if (!_format.isValidData(data)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'البيانات غير صالحة لصيغة ${_format.label}'
                : 'Invalid data for ${_format.label}',
          ),
        ),
      );
      return;
    }
    final title = _titleController.text.trim();
    setState(() {
      _items.add(
        BarcodeLabelItem(
          data: data,
          format: _format,
          title: title.isEmpty ? null : title,
        ),
      );
      _dataController.clear();
      _titleController.clear();
    });
  }

  Future<void> _copySvg(bool isAr) async {
    final svg = BarcodeExportService.buildLabelSheetSvg(
      _items,
      columns: _columns,
    );
    await Clipboard.setData(ClipboardData(text: svg));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم نسخ كود SVG لورقة الملصقات' : 'Label sheet SVG copied',
        ),
      ),
    );
  }

  Future<void> _shareSvg() async {
    try {
      final svg = BarcodeExportService.buildLabelSheetSvg(
        _items,
        columns: _columns,
      );
      await BarcodeExportService.shareSvg(
        svg,
        fileName: 'barcode_labels.svg',
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<BarcodeCodeFormat>(
                initialValue: _format,
                decoration: InputDecoration(
                  labelText: isAr ? 'الصيغة' : 'Format',
                ),
                items: [
                  for (final fmt in BarcodeCodeFormat.values)
                    DropdownMenuItem(value: fmt, child: Text(fmt.label)),
                ],
                onChanged: (next) {
                  if (next != null) setState(() => _format = next);
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 110,
              child: DropdownButtonFormField<int>(
                initialValue: _columns,
                decoration: InputDecoration(
                  labelText: isAr ? 'الأعمدة' : 'Columns',
                ),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1')),
                  DropdownMenuItem(value: 2, child: Text('2')),
                  DropdownMenuItem(value: 3, child: Text('3')),
                  DropdownMenuItem(value: 4, child: Text('4')),
                ],
                onChanged: (next) {
                  if (next != null) setState(() => _columns = next);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _titleController,
          decoration: InputDecoration(
            labelText: isAr
                ? 'عنوان الملصق (اختياري)'
                : 'Label Title (optional)',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _dataController,
                decoration: InputDecoration(
                  labelText: isAr ? 'محتوى الملصق *' : 'Label Data *',
                  hintText: _format == BarcodeCodeFormat.ean13
                      ? '5901234123457'
                      : 'SKU-1001',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.icon(
              onPressed: () => _addItem(isAr),
              icon: const Icon(Icons.add_rounded, size: AppIconSize.sm),
              label: Text(isAr ? 'إضافة' : 'Add'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Text(
              isAr
                  ? 'أضف ملصقاً واحداً على الأقل لتجهيز ورقة الطباعة'
                  : 'Add at least one label to build a printable SVG sheet.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else ...[
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns.clamp(1, 3),
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              childAspectRatio: 1.2,
            ),
            itemCount: _items.length,
            itemBuilder: (context, index) {
              final item = _items[index];
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (item.title != null)
                            Text(
                              item.title!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall,
                            ),
                          Expanded(
                            child: Center(
                              child: AppBarcodeView(
                                data: item.data,
                                format: item.format,
                                width: 140,
                                height: 64,
                                drawText: false,
                                padding: const EdgeInsets.all(4),
                              ),
                            ),
                          ),
                          Text(
                            item.data,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () => setState(() => _items.removeAt(index)),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => unawaited(_copySvg(isAr)),
                icon: const Icon(Icons.copy_outlined, size: AppIconSize.sm),
                label: Text(isAr ? 'نسخ SVG' : 'Copy SVG'),
              ),
              FilledButton.icon(
                onPressed: () => unawaited(_shareSvg()),
                icon: const Icon(Icons.print_outlined, size: AppIconSize.sm),
                label: Text(isAr ? 'مشاركة / تصدير SVG' : 'Share SVG Sheet'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
