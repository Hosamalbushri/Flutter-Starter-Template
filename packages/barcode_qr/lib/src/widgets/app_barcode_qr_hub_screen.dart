import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';

import '../models/barcode_qr_models.dart';
import '../services/barcode_export_service.dart';
import '../services/barcode_history_store.dart';
import '../services/barcode_payload_parser.dart';
import 'app_barcode_form_field.dart';
import 'app_barcode_generator_widget.dart';
import 'app_barcode_history_view.dart';
import 'app_barcode_label_sheet_widget.dart';
import 'app_barcode_payload_builder_widget.dart';
import 'app_barcode_payload_result_card.dart';
import 'app_barcode_scanner_screen.dart';
import 'app_barcode_view.dart';

/// All-in-one Material 3 studio screen exposing every feature of `barcode_qr`:
/// single & batch scanning, 13-format freeform & structured payload generation,
/// smart payload inspection, multi-column SVG label sheets, and history.
class AppBarcodeQrHubScreen extends StatefulWidget {
  const AppBarcodeQrHubScreen({
    super.key,
    this.historyStore,
    this.initialTabIndex = 0,
  });

  /// Optional external history store; defaults to an in-memory store.
  final BarcodeHistoryStore? historyStore;

  /// Initial tab index (`0`: Scan, `1`: Generate, `2`: Inspect & Labels, `3`: History).
  final int initialTabIndex;

  @override
  State<AppBarcodeQrHubScreen> createState() => _AppBarcodeQrHubScreenState();
}

class _AppBarcodeQrHubScreenState extends State<AppBarcodeQrHubScreen> {
  late final BarcodeHistoryStore _historyStore;
  late final bool _ownsStore;
  late int _tabIndex;

  final List<BarcodeScanResult> _recentScans = [];
  final _formFieldController = TextEditingController();
  final _inspectorController = TextEditingController();

  bool _useStructuredBuilder = false;
  String _generatorInitialData = 'https://example.com';
  int _generatorSeed = 0;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.historyStore == null;
    _historyStore = widget.historyStore ?? InMemoryBarcodeHistoryStore();
    _tabIndex = widget.initialTabIndex.clamp(0, 3);
  }

  @override
  void dispose() {
    _formFieldController.dispose();
    _inspectorController.dispose();
    if (_ownsStore && _historyStore is ChangeNotifier) {
      (_historyStore as ChangeNotifier).dispose();
    }
    super.dispose();
  }

  Future<void> _recordHistory({
    required String rawValue,
    required BarcodeHistorySource source,
    BarcodeCodeFormat? format,
  }) async {
    await _historyStore.add(
      BarcodeHistoryEntry(
        id: '${DateTime.now().microsecondsSinceEpoch}-${rawValue.hashCode}',
        rawValue: rawValue,
        format: format,
        source: source,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _openSingleScan() async {
    final result = await BarcodeScannerHelper.openScanner(context);
    if (result == null || !mounted) return;
    setState(() => _recentScans.insert(0, result));
    await _recordHistory(
      rawValue: result.rawValue,
      source: BarcodeHistorySource.scanned,
      format: result.format,
    );
  }

  Future<void> _openBatchScan() async {
    final results = await BarcodeScannerHelper.openBatchScanner(context);
    if (results == null || results.isEmpty || !mounted) return;
    final now = DateTime.now();
    setState(() {
      _recentScans.insertAll(
        0,
        results.reversed.map(
          (item) => BarcodeScanResult(
            rawValue: item.rawValue,
            format: item.format,
            scannedAt: now,
          ),
        ),
      );
    });
    for (final item in results) {
      await _recordHistory(
        rawValue: item.rawValue,
        source: BarcodeHistorySource.scanned,
        format: item.format,
      );
    }
  }

  void _openInGenerator(String raw) {
    setState(() {
      _generatorInitialData = raw;
      _generatorSeed++;
      _useStructuredBuilder = false;
      _tabIndex = 1;
    });
  }

  Future<void> _showHistoryDetail(BarcodeHistoryEntry entry) async {
    final format = entry.format ?? BarcodeCodeFormat.qrCode;
    final renderFormat = format.isValidData(entry.rawValue)
        ? format
        : BarcodeCodeFormat.qrCode;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (renderFormat.isValidData(entry.rawValue)) ...[
              Center(
                child: AppBarcodeView(
                  data: entry.rawValue,
                  format: renderFormat,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            AppBarcodePayloadResultCard(
              rawValue: entry.rawValue,
              onUseInGenerator: (raw) {
                Navigator.of(context).pop();
                _openInGenerator(raw);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isAr ? 'استوديو الباركود و QR' : 'Barcode & QR Studio',
        ),
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildScanTab(isAr),
          _buildGenerateTab(isAr),
          _buildInspectAndLabelsTab(isAr),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: AppBarcodeHistoryView(
              store: _historyStore,
              onEntryTap: (entry) => unawaited(_showHistoryDetail(entry)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: const Icon(Icons.qr_code_scanner_rounded),
            label: isAr ? 'المسح' : 'Scan',
          ),
          NavigationDestination(
            icon: const Icon(Icons.qr_code_2_outlined),
            selectedIcon: const Icon(Icons.qr_code_2_rounded),
            label: isAr ? 'الإنشاء' : 'Generate',
          ),
          NavigationDestination(
            icon: const Icon(Icons.label_important_outline),
            selectedIcon: const Icon(Icons.label_important_rounded),
            label: isAr ? 'المحلل والملصقات' : 'Inspect',
          ),
          NavigationDestination(
            icon: const Icon(Icons.history_outlined),
            selectedIcon: const Icon(Icons.history_rounded),
            label: isAr ? 'السجل' : 'History',
          ),
        ],
      ),
    );
  }

  Widget _buildScanTab(bool isAr) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            FilledButton.icon(
              onPressed: () => unawaited(_openSingleScan()),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(isAr ? 'مسح رمز واحد' : 'Single Scan'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => unawaited(_openBatchScan()),
              icon: const Icon(Icons.burst_mode_outlined),
              label: Text(isAr ? 'مسح متعدد (Batch)' : 'Batch Scan'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppBarcodeFormField(
          controller: _formFieldController,
          labelText: isAr
              ? 'حقل إدخال مع مسح فوري'
              : 'Barcode Input Field (with Scan)',
          hintText: isAr ? 'أو امسح رمزاً بالكاميرا' : 'Or scan with camera',
          validationFormat: BarcodeCodeFormat.code128,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          isAr ? 'نتائج المسح الأخيرة' : 'Recent Scan Results',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_recentScans.isEmpty)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                isAr
                    ? 'اضغط على "مسح رمز واحد" أو "مسح متعدد" لعرض النتائج وتحليلها تلقائياً.'
                    : 'Tap Single Scan or Batch Scan to decode and inspect codes.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final scan in _recentScans) ...[
            AppBarcodePayloadResultCard(
              rawValue: scan.rawValue,
              onUseInGenerator: _openInGenerator,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }

  Widget _buildGenerateTab(bool isAr) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment<bool>(
              value: false,
              icon: const Icon(Icons.barcode_reader),
              label: Text(isAr ? 'جميع الصيغ (13)' : 'All Formats (13)'),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: const Icon(Icons.dashboard_customize_outlined),
              label: Text(isAr ? 'قوالب مهيكلة' : 'Templates'),
            ),
          ],
          selected: {_useStructuredBuilder},
          onSelectionChanged: (selection) {
            setState(() => _useStructuredBuilder = selection.first);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        if (!_useStructuredBuilder)
          AppBarcodeGeneratorWidget(
            key: ValueKey('gen_$_generatorSeed'),
            initialData: _generatorInitialData,
          )
        else
          AppBarcodePayloadBuilderWidget(
            onGenerated: (raw, fmt) => unawaited(
              _recordHistory(
                rawValue: raw,
                source: BarcodeHistorySource.generated,
                format: fmt,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInspectAndLabelsTab(bool isAr) {
    final samples = <MapEntry<String, String>>[
      MapEntry(
        isAr ? 'فاتورة ZATCA' : 'ZATCA',
        BarcodePayloadBuilder.zatca(
          sellerName: 'Acme Store',
          vatNumber: '310122393500003',
          timestamp: '2026-12-01T10:00:00Z',
          invoiceTotal: '115.00',
          vatTotal: '15.00',
        ),
      ),
      MapEntry(
        'Wi-Fi',
        BarcodePayloadBuilder.wifi(ssid: 'OfficeNet', password: 'Secret123'),
      ),
      MapEntry(
        'vCard',
        BarcodePayloadBuilder.vCard(
          name: 'Sara Ali',
          phone: '+966500000000',
          email: 'sara@example.com',
        ),
      ),
      const MapEntry(
        'EPC Pay',
        'BCD\n002\n1\nSCT\nCOBADEFFXXX\nAcme GmbH\nDE89370400440532013000\nEUR12.50\n\nINV-99',
      ),
      const MapEntry('GS1', '01095011015300031727123110LOT42'),
    ];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          isAr ? 'محلل الحمولات الذكي' : 'Smart Payload Inspector',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final sample in samples)
              ActionChip(
                label: Text(sample.key),
                onPressed: () {
                  _inspectorController.text = sample.value;
                  setState(() {});
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _inspectorController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: isAr
                ? 'الصق أي نص باركود أو QR لتحليله'
                : 'Paste raw barcode/QR text to inspect',
            suffixIcon: _inspectorController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _inspectorController.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppBarcodePayloadResultCard(
          rawValue: _inspectorController.text,
          onUseInGenerator: _openInGenerator,
        ),
        const SizedBox(height: AppSpacing.lg),
        const Divider(),
        const SizedBox(height: AppSpacing.md),
        Text(
          isAr ? 'ورقة ملصقات للطباعة (SVG)' : 'Printable Label Sheet (SVG)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        const AppBarcodeLabelSheetWidget(
          initialItems: [
            BarcodeLabelItem(data: 'SKU-1001', title: 'Item A'),
            BarcodeLabelItem(
              data: 'https://example.com',
              format: BarcodeCodeFormat.qrCode,
              title: 'Web',
            ),
          ],
        ),
      ],
    );
  }
}
