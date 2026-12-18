// fst:document:engine:start
import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:printing/printing.dart';
import 'package:shared_contracts/shared_contracts.dart';

import 'entitlements_scope.dart';
import 'feature_gate.dart';
import 'pdf_font_resolver.dart';

/// Entry point for opening the unified report preview, print, share, and
/// export screen from any feature package.
abstract final class UnifiedPrintHelper {
  /// Optional hook populated by `core_settings` (when enabled) to supply
  /// persisted [DocumentEngineSettings] to all unified preview/export flows.
  static DocumentEngineSettings? Function()? settingsResolver;

  /// Opens [UnifiedReportPreviewScreen] on the root navigator so shell bottom
  /// navigation bars stay hidden.
  static Future<void> openPreview(
    BuildContext context, {
    required UnifiedPrintConfig config,
  }) async {
    final dataset = config.dataset;
    if (dataset != null && dataset.rows.isEmpty) {
      final message = config.emptyMessage ?? context.l10n.reportPrintEmpty;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }

    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => UnifiedReportPreviewScreen(config: config),
      ),
    );
  }
}

/// Unified preview-first screen for printing, sharing, and exporting any
/// [UnifiedPrintConfig] produced by a feature package.
class UnifiedReportPreviewScreen extends StatefulWidget {
  const UnifiedReportPreviewScreen({
    super.key,
    required this.config,
  });

  final UnifiedPrintConfig config;

  @override
  State<UnifiedReportPreviewScreen> createState() =>
      _UnifiedReportPreviewScreenState();
}

enum _GenerationStage { loadingData, renderingPdf }

class _UnifiedReportPreviewScreenState
    extends State<UnifiedReportPreviewScreen> {
  DocumentDataset? _dataset;
  DocumentDataset? _previewDataset;
  DocumentDataSource? _dataSource;
  late PdfReportOptions _options;
  Uint8List? _pdfBytes;
  Uint8List? _cachedFullPdfBytes;
  bool _isGenerating = true;
  _GenerationStage _stage = _GenerationStage.loadingData;
  bool _isExporting = false;
  bool _isPrinting = false;
  bool _hasError = false;
  bool _isEmpty = false;
  bool _initialized = false;
  bool _isPreviewTruncated = false;
  int _totalRows = 0;
  int _pdfVersion = 0;
  int _requestId = 0;
  CancellationToken? _activeCancelToken;

  bool get _isBusy => _isExporting || _isPrinting;

  @override
  void initState() {
    super.initState();
    final resolvedSettings = UnifiedPrintHelper.settingsResolver?.call();
    _options = resolvedSettings != null
        ? resolvedSettings.applyToPdfOptions(widget.config.pdfOptions)
        : widget.config.pdfOptions;
  }

  @override
  void dispose() {
    _activeCancelToken?.cancel('Screen disposed');
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _generatePdf();
    }
  }

  Future<void> _generatePdf() async {
    _activeCancelToken?.cancel('Superseded by newer print request');
    final token = CancellationToken();
    _activeCancelToken = token;
    final requestId = ++_requestId;

    setState(() {
      _isGenerating = true;
      _cachedFullPdfBytes = null;
      _stage = _dataset == null
          ? _GenerationStage.loadingData
          : _GenerationStage.renderingPdf;
      _hasError = false;
      _isEmpty = false;
    });
    final l10n = context.l10n;
    try {
      final maxRows = widget.config.maxPreviewRows;
      final DocumentDataset previewDataset;
      final bool isTruncated;
      final int totalRowCount;

      if (widget.config.hasLazyDataSource && _dataset == null) {
        final ds = _dataSource ??= widget.config.resolveDataSource()!;
        final knownCount = await ds.getRowCount(cancellationToken: token);
        if (!mounted || requestId != _requestId || token.isCancelled) return;
        previewDataset =
            _previewDataset ??= await ds.toDataset(
              limit: maxRows > 0 ? maxRows : null,
              cancellationToken: token,
            );
        if (!mounted || requestId != _requestId || token.isCancelled) return;
        totalRowCount = knownCount ?? previewDataset.rows.length;
        isTruncated = maxRows > 0 && totalRowCount > previewDataset.rows.length;
      } else {
        final dataset = _dataset ?? await widget.config.resolveDataset();
        if (!mounted || requestId != _requestId || token.isCancelled) return;
        _dataset = dataset;
        totalRowCount = dataset.rows.length;
        isTruncated = maxRows > 0 && totalRowCount > maxRows;
        previewDataset = isTruncated
            ? DocumentDataset(
                definition: dataset.definition,
                rows: dataset.rows.take(maxRows).toList(growable: false),
              )
            : dataset;
      }

      if (previewDataset.rows.isEmpty) {
        setState(() {
          _pdfBytes = null;
          _isEmpty = true;
          _isGenerating = false;
        });
        return;
      }

      if (_stage != _GenerationStage.renderingPdf ||
          _totalRows != totalRowCount) {
        setState(() {
          _totalRows = totalRowCount;
          _stage = _GenerationStage.renderingPdf;
        });
      }

      final resolvedOptions = await PdfFontResolver.resolve(_options);
      if (!mounted || requestId != _requestId || token.isCancelled) return;
      final renderer = PdfReportRenderer(options: resolvedOptions);
      final raw = await renderer.render(
        widget.config.reportDefinition,
        previewDataset,
        cancellationToken: token,
      );
      if (!mounted || requestId != _requestId || token.isCancelled) return;
      setState(() {
        _pdfBytes = Uint8List.fromList(raw);
        _pdfVersion++;
        _isPreviewTruncated = isTruncated;
        _totalRows = totalRowCount;
        _isGenerating = false;
      });
    } on DocumentCancellationFailure {
      // Ignore superseded/cancelled renders.
    } on Object catch (e, st) {
      debugPrint('UnifiedReportPreviewScreen._generatePdf error: $e\n$st');
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _isGenerating = false;
        _hasError = _pdfBytes == null;
      });
      if (_pdfBytes != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.documentReportPdfFailure)),
        );
      }
    }
  }

  void _updateOptions(PdfReportOptions next) {
    setState(() => _options = next);
    _generatePdf();
  }

  Future<void> _openSettingsSheet() async {
    final updated = await showModalBottomSheet<PdfReportOptions>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _PrintSettingsSheet(
        config: widget.config,
        initialOptions: _options,
      ),
    );
    if (updated != null && mounted) {
      _updateOptions(updated);
    }
  }

  Future<Uint8List?> _buildFullPdfBytes() async {
    final previewBytes = _pdfBytes;
    if (previewBytes == null) return null;
    if (!_isPreviewTruncated) return previewBytes;
    if (_cachedFullPdfBytes != null) return _cachedFullPdfBytes;

    setState(() => _isExporting = true);
    try {
      final dataset = _dataset ??= await widget.config.resolveDataset();
      final resolvedOptions = await PdfFontResolver.resolve(_options);
      final raw = await PdfReportRenderer(
        options: resolvedOptions,
      ).render(widget.config.reportDefinition, dataset);
      final fullBytes = Uint8List.fromList(raw);
      _cachedFullPdfBytes = fullBytes;
      return fullBytes;
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _printPdf() async {
    if (_isBusy) return;
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements != null && !entitlements.canConsume(QuotaKey.documents)) {
      return;
    }
    setState(() => _isPrinting = true);
    try {
      final bytes = await _buildFullPdfBytes();
      if (bytes == null || !mounted) return;
      final printed = await Printing.layoutPdf(
        name: widget.config.title,
        onLayout: (_) async => bytes,
      );
      if (printed) {
        entitlements?.adjustLocalUsage(QuotaKey.documents, 1);
      }
    } on Object catch (e, st) {
      debugPrint('UnifiedReportPreviewScreen._printPdf error: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.documentReportPdfFailure)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  Future<void> _sharePdf() async {
    if (_isBusy) return;
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements != null && !entitlements.canConsume(QuotaKey.documents)) {
      return;
    }
    setState(() => _isPrinting = true);
    try {
      final bytes = await _buildFullPdfBytes();
      if (bytes == null || !mounted) return;
      final shared = await Printing.sharePdf(
        bytes: bytes,
        filename: '${widget.config.safeFileNamePrefix}.pdf',
      );
      if (shared) {
        entitlements?.adjustLocalUsage(QuotaKey.documents, 1);
      }
    } on Object catch (e, st) {
      debugPrint('UnifiedReportPreviewScreen._sharePdf error: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.documentReportPdfFailure)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  Future<void> _printThermal() async {
    if (_isBusy) return;
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements != null && !entitlements.canConsume(QuotaKey.documents)) {
      return;
    }
    final l10n = context.l10n;
    setState(() => _isPrinting = true);
    try {
      final dataset = _dataset ?? await widget.config.resolveDataset();
      _dataset = dataset;
      final evaluated = const ReportEngine().evaluate(
        widget.config.reportDefinition,
        dataset,
      );
      final resolvedSettings = UnifiedPrintHelper.settingsResolver?.call();
      final adapter = ThermalReportAdapter(
        paperWidth:
            resolvedSettings?.thermalPaperWidth ??
            widget.config.thermalPaperWidth,
      );
      final bytes = adapter.renderReport(evaluated);
      if (widget.config.onThermalPrintBytes != null) {
        await widget.config.onThermalPrintBytes!(bytes);
      }
      entitlements?.adjustLocalUsage(QuotaKey.documents, 1);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.documentThermalSuccessBytes(bytes.length))),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.documentThermalFailure)),
      );
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  Future<void> _exportAs(String format) async {
    if (_isExporting) return;
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements != null &&
        (!entitlements.hasFeature(PaidFeature.documentExport) ||
            !entitlements.canConsume(QuotaKey.documents))) {
      return;
    }
    final l10n = context.l10n;
    setState(() => _isExporting = true);
    try {
      final dataset = _dataset ?? await widget.config.resolveDataset();
      _dataset = dataset;
      final Uint8List exportBytes;
      if (format == 'pdf') {
        if (!_isPreviewTruncated && _pdfBytes != null) {
          exportBytes = _pdfBytes!;
        } else {
          final resolvedOptions = await PdfFontResolver.resolve(_options);
          exportBytes = Uint8List.fromList(
            await PdfReportRenderer(
              options: resolvedOptions,
            ).render(widget.config.reportDefinition, dataset),
          );
        }
      } else {
        final resolvedSettings = UnifiedPrintHelper.settingsResolver?.call();
        final isRtl = widget.config.reportDefinition.isRtl;
        final registry = resolvedSettings != null
            ? DocumentFormatRegistry.withSettings(
                resolvedSettings,
                isRtl: isRtl,
              )
            : DocumentFormatRegistry.standard();
        final raw = await registry
            .getExportAdapter(format)
            .export(
              dataset,
              const ExportDefinition(protectFormulas: true),
            );
        exportBytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
      }

      final uri = await FilePicker.saveFile(
        fileName: '${widget.config.safeFileNamePrefix}.$format',
        bytes: exportBytes,
        mimeType: _mimeTypeFor(format),
      );
      if (uri != null) {
        entitlements?.adjustLocalUsage(QuotaKey.documents, 1);
      }
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.documentExportFailure)),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  static String _mimeTypeFor(String format) => switch (format) {
    'csv' => 'text/csv',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'json' => 'application/json',
    'pdf' => 'application/pdf',
    _ => 'application/octet-stream',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final showSettingsButton =
        widget.config.allowLayoutCustomization ||
        widget.config.allowPaperCustomization ||
        widget.config.allowFontSizeCustomization;

    return AppScaffold(
      title: widget.config.title,
      padding: EdgeInsets.zero,
      actions: [
        if (showSettingsButton)
          IconButton(
            tooltip: isRtl
                ? 'إعدادات الطباعة والتصميم'
                : 'Print & layout settings',
            onPressed: _isGenerating ? null : _openSettingsSheet,
            icon: const Icon(Icons.tune_rounded),
          ),
        IconButton(
          tooltip: l10n.activationRefresh,
          onPressed: _isGenerating ? null : _generatePdf,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      body: Column(
        children: [
          if (widget.config.showQuotaBanner)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: QuotaUsageBanner(
                quotaKey: QuotaKey.documents,
                label: l10n.activationDocumentsQuota,
                unlimitedLabel: l10n.activationUnlimited,
                upgradeLabel: l10n.activationUpgradeButton,
                onUpgradeTap: () => context.push<void>('/activation'),
              ),
            ),
          if (_isPreviewTruncated)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isRtl
                          ? 'معاينة أول ${widget.config.maxPreviewRows} من $_totalRows سجل (ستُدرج جميع السجلات عند الطباعة أو التصدير)'
                          : 'Previewing first ${widget.config.maxPreviewRows} of $_totalRows rows (all rows included on print & export)',
                      style: context.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ColoredBox(
              color: colorScheme.surfaceContainerLow,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildCanvas(context, l10n, colorScheme, isRtl),
                  if (_isBusy && _isPreviewTruncated)
                    ColoredBox(
                      color: colorScheme.scrim.withValues(alpha: 0.35),
                      child: Center(
                        child: _ReportWaitingCard(
                          icon: Icons.file_download_outlined,
                          title: isRtl
                              ? 'جاري إنشاء الملف الكامل ($_totalRows سجل)...'
                              : 'Preparing full export ($_totalRows rows)...',
                          subtitle: isRtl
                              ? 'يرجى الانتظار حتى تكتمل معالجة جميع السجلات'
                              : 'Please wait while all rows are rendered',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_isBusy) const LinearProgressIndicator(minHeight: 2),
          ReportPreviewActionBar(
            hasPdf: _pdfBytes != null && !_isBusy && !_isEmpty,
            isExporting: _isBusy || _isEmpty || _hasError,
            exportFormats: widget.config.exportFormats.toSet().toList(
              growable: false,
            ),
            onPrint: _printPdf,
            onShare: _sharePdf,
            onThermalPrint: widget.config.enableThermalPrint
                ? _printThermal
                : null,
            onExportFormat: _exportAs,
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
    bool isRtl,
  ) {
    if (_hasError && _pdfBytes == null) {
      return AppErrorView(
        title: l10n.documentReportPdfFailure,
        message: l10n.documentReportPdfFailure,
        retryLabel: l10n.activationRefresh,
        onRetry: _generatePdf,
      );
    }

    if (_isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.description_outlined,
                size: 48,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                widget.config.emptyMessage ?? context.l10n.reportPrintEmpty,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_isGenerating || _pdfBytes == null) {
      final title = switch (_stage) {
        _GenerationStage.loadingData =>
          isRtl ? 'جاري تجهيز البيانات...' : 'Loading report data...',
        _GenerationStage.renderingPdf =>
          _totalRows > 0
              ? (isRtl
                    ? 'جاري توليد المعاينة ($_totalRows سجل)...'
                    : 'Generating preview ($_totalRows rows)...')
              : (isRtl ? 'جاري تجهيز المعاينة...' : 'Preparing preview...'),
      };
      final subtitle = isRtl
          ? 'يتم تنسيق الجدول والخطوط في الخلفية'
          : 'Formatting table and fonts in the background';
      return Center(
        child: _ReportWaitingCard(
          icon: Icons.picture_as_pdf_rounded,
          title: title,
          subtitle: subtitle,
          onCancel: () {
            _activeCancelToken?.cancel('Cancelled by user');
            Navigator.of(context).maybePop();
          },
        ),
      );
    }

    return PdfPreview(
      key: ValueKey(_pdfVersion),
      build: (_) async => _pdfBytes!,
      dpi: 96,
      useActions: false,
      canChangeOrientation: false,
      canChangePageFormat: false,
      canDebug: false,
      scrollViewDecoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
      ),
      previewPageMargin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      pdfPreviewPageDecoration: BoxDecoration(
        color: context.semanticColors.paperSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
    );
  }
}

class _PrintSettingsSheet extends StatefulWidget {
  const _PrintSettingsSheet({
    required this.config,
    required this.initialOptions,
  });

  final UnifiedPrintConfig config;
  final PdfReportOptions initialOptions;

  @override
  State<_PrintSettingsSheet> createState() => _PrintSettingsSheetState();
}

class _PrintSettingsSheetState extends State<_PrintSettingsSheet> {
  late PdfReportOptions _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialOptions;
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isRtl ? 'إعدادات الصفحة والطباعة' : 'Page & Print Settings',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (widget.config.allowLayoutCustomization) ...[
              Text(
                isRtl ? 'شكل التقرير' : 'Report Layout',
                style: context.textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<ReportLayoutStyle>(
                segments: [
                  for (final style in ReportLayoutStyle.values)
                    ButtonSegment(
                      value: style,
                      icon: Icon(_layoutIcon(style), size: 16),
                      label: Text(_layoutLabel(style, isRtl)),
                    ),
                ],
                selected: {_draft.layoutStyle},
                onSelectionChanged: (selection) => setState(
                  () => _draft = _draft.copyWith(layoutStyle: selection.first),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (widget.config.allowPaperCustomization) ...[
              Text(
                isRtl ? 'حجم الورق' : 'Paper Size',
                style: context.textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<PdfPageSize>(
                segments: [
                  for (final size in PdfPageSize.values)
                    ButtonSegment(
                      value: size,
                      label: Text(size.name.toUpperCase()),
                    ),
                ],
                selected: {_draft.pageSize},
                onSelectionChanged: (selection) => setState(
                  () => _draft = _draft.copyWith(pageSize: selection.first),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isRtl ? 'اتجاه الصفحة' : 'Orientation',
                style: context.textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<PdfOrientation>(
                segments: [
                  ButtonSegment(
                    value: PdfOrientation.portrait,
                    icon: const Icon(Icons.stay_current_portrait, size: 16),
                    label: Text(isRtl ? 'عمودي' : 'Portrait'),
                  ),
                  ButtonSegment(
                    value: PdfOrientation.landscape,
                    icon: const Icon(Icons.stay_current_landscape, size: 16),
                    label: Text(isRtl ? 'أفقي' : 'Landscape'),
                  ),
                ],
                selected: {_draft.orientation},
                onSelectionChanged: (selection) => setState(
                  () => _draft = _draft.copyWith(orientation: selection.first),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (widget.config.allowFontSizeCustomization) ...[
              Text(
                isRtl ? 'حجم الخط' : 'Font Size',
                style: context.textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<double>(
                segments: [
                  ButtonSegment(
                    value: 8,
                    label: Text(isRtl ? 'صغير (8)' : 'Small (8pt)'),
                  ),
                  ButtonSegment(
                    value: 9,
                    label: Text(isRtl ? 'متوسط (9)' : 'Medium (9pt)'),
                  ),
                  ButtonSegment(
                    value: 11,
                    label: Text(isRtl ? 'كبير (11)' : 'Large (11pt)'),
                  ),
                ],
                selected: {
                  if (const [8.0, 9.0, 11.0].contains(_draft.bodyFontSize))
                    _draft.bodyFontSize
                  else
                    9.0,
                },
                onSelectionChanged: (selection) {
                  final size = selection.first;
                  setState(
                    () => _draft = _draft.copyWith(
                      bodyFontSize: size,
                      headerFontSize: size + 1,
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(isRtl ? 'تظليل الصفوف المتناوب' : 'Striped Rows'),
              value: _draft.stripedRows,
              onChanged: (value) =>
                  setState(() => _draft = _draft.copyWith(stripedRows: value)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(isRtl ? 'إظهار حدود الجدول' : 'Show Grid Lines'),
              value: _draft.showGridLines,
              onChanged: (value) => setState(
                () => _draft = _draft.copyWith(showGridLines: value),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_draft),
              child: Text(isRtl ? 'تطبيق على المعاينة' : 'Apply to Preview'),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _layoutIcon(ReportLayoutStyle style) => switch (style) {
    ReportLayoutStyle.standardTable => Icons.table_rows_outlined,
    ReportLayoutStyle.compactTable => Icons.view_headline_outlined,
    ReportLayoutStyle.detailedCards => Icons.view_agenda_outlined,
  };

  static String _layoutLabel(ReportLayoutStyle style, bool isRtl) =>
      switch (style) {
        ReportLayoutStyle.standardTable => isRtl ? 'جدول' : 'Table',
        ReportLayoutStyle.compactTable => isRtl ? 'مضغوط' : 'Compact',
        ReportLayoutStyle.detailedCards => isRtl ? 'بطاقات' : 'Cards',
      };
}

/// Reusable bottom action bar for report preview screens (print, share,
/// optional thermal receipt printing, and tabular/PDF export formats).
class ReportPreviewActionBar extends StatelessWidget {
  const ReportPreviewActionBar({
    super.key,
    required this.hasPdf,
    required this.isExporting,
    required this.onPrint,
    required this.onShare,
    required this.onExportFormat,
    this.onThermalPrint,
    this.exportFormats = const <String>['csv', 'xlsx', 'json', 'pdf'],
  });

  final bool hasPdf;
  final bool isExporting;
  final VoidCallback onPrint;
  final VoidCallback onShare;
  final VoidCallback? onThermalPrint;
  final ValueChanged<String> onExportFormat;
  final List<String> exportFormats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final limitMessage = l10n.activationQuotaExceeded(
      EntitlementsScope.maybeOf(context)?.quotaFor(QuotaKey.documents).limit ??
          0,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: QuotaActionGate(
                    quotaKey: QuotaKey.documents,
                    limitReachedTitle: l10n.activationUsageLimits,
                    limitReachedMessage: limitMessage,
                    upgradeLabel: l10n.activationUpgradeButton,
                    cancelLabel: l10n.commonCancel,
                    onUpgradeTap: () => context.push<void>('/activation'),
                    onPressed: onPrint,
                    builder: (context, gatedOnPressed) => FilledButton.icon(
                      onPressed: hasPdf ? gatedOnPressed : null,
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: Text(
                        Localizations.maybeLocaleOf(context)?.languageCode ==
                                'ar'
                            ? 'طباعة'
                            : 'Print',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: QuotaActionGate(
                    quotaKey: QuotaKey.documents,
                    limitReachedTitle: l10n.activationUsageLimits,
                    limitReachedMessage: limitMessage,
                    upgradeLabel: l10n.activationUpgradeButton,
                    cancelLabel: l10n.commonCancel,
                    onUpgradeTap: () => context.push<void>('/activation'),
                    onPressed: onShare,
                    builder: (context, gatedOnPressed) => OutlinedButton.icon(
                      onPressed: hasPdf ? gatedOnPressed : null,
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: Text(l10n.commonShare),
                    ),
                  ),
                ),
                if (onThermalPrint != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.outlined(
                    tooltip: l10n.documentReportsPrintThermal,
                    onPressed: onThermalPrint,
                    icon: const Icon(Icons.receipt_long_outlined, size: 20),
                  ),
                ],
              ],
            ),
            if (exportFormats.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Text(
                      '${l10n.documentExportFormatLabel}:',
                      style: context.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    for (final format in exportFormats) ...[
                      QuotaActionGate(
                        feature: PaidFeature.documentExport,
                        quotaKey: QuotaKey.documents,
                        limitReachedTitle: l10n.activationUsageLimits,
                        limitReachedMessage: limitMessage,
                        upgradeLabel: l10n.activationUpgradeButton,
                        cancelLabel: l10n.commonCancel,
                        onUpgradeTap: () => context.push<void>('/activation'),
                        onPressed: () => onExportFormat(format),
                        builder: (context, gatedOnPressed) => ActionChip(
                          avatar: const Icon(Icons.download_outlined, size: 15),
                          label: Text(format.toUpperCase()),
                          visualDensity: VisualDensity.compact,
                          onPressed: isExporting ? null : gatedOnPressed,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReportWaitingCard extends StatelessWidget {
  const _ReportWaitingCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onCancel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      margin: const EdgeInsets.all(AppSpacing.lg),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.7),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 26,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: const LinearProgressIndicator(minHeight: 4),
          ),
          if (onCancel != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: onCancel,
              child: Text(context.l10n.commonCancel),
            ),
          ],
        ],
      ),
    );
  }
}

// fst:document:engine:end
