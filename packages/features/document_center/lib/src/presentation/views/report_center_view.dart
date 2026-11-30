import 'dart:typed_data';

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:printing/printing.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';

import '../bloc/document_center_cubit.dart';
import '../bloc/document_center_state.dart';

/// Preview-first unified tab view: shows the rendered report preview prominently
/// with a compact template selector on top and a persistent bottom action bar
/// for printing (OS PDF & thermal), sharing, and exporting.
class ReportCenterView extends StatelessWidget {
  const ReportCenterView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<DocumentCenterCubit>();
    final colorScheme = context.colorScheme;

    return BlocBuilder<DocumentCenterCubit, DocumentCenterState>(
      builder: (context, state) {
        return Column(
          children: [
            // Compact Top Header: Quota Banner + Template Selector
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  QuotaUsageBanner(
                    quotaKey: QuotaKey.documents,
                    label: l10n.activationDocumentsQuota,
                    unlimitedLabel: l10n.activationUnlimited,
                    upgradeLabel: l10n.activationUpgradeButton,
                    onUpgradeTap: () => context.push<void>('/activation'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Text(
                        l10n.documentReportsSelectTemplate,
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: state.selectedReportKey,
                          isDense: true,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'sales',
                              child: Text(l10n.documentReportsSales),
                            ),
                            DropdownMenuItem(
                              value: 'inventory',
                              child: Text(l10n.documentReportsInventory),
                            ),
                            DropdownMenuItem(
                              value: 'statement',
                              child: Text(l10n.documentReportsStatement),
                            ),
                            DropdownMenuItem(
                              value: 'invoice',
                              child: Text(l10n.documentReportsInvoice),
                            ),
                            DropdownMenuItem(
                              value: 'general',
                              child: Text(l10n.documentReportsGeneral),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) cubit.selectReport(val);
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton(
                        tooltip: l10n.documentReportsGeneratePdf,
                        onPressed: state.isGeneratingReport
                            ? null
                            : cubit.generatePdfReport,
                        icon: state.isGeneratingReport
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  if (state.reportNotice != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        _localizedNotice(context, state),
                        style: TextStyle(
                          color: colorScheme.onPrimaryContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Main Live PDF Preview Canvas (takes majority of viewport)
            Expanded(
              child: state.generatedPdfBytes != null
                  ? PdfPreview(
                      build: (format) => state.generatedPdfBytes!,
                      dpi: 96,
                      useActions: false,
                      canChangeOrientation: false,
                      canChangePageFormat: false,
                      canDebug: false,
                    )
                  : const Center(
                      child: CircularProgressIndicator(),
                    ),
            ),

            // Persistent Bottom Action Bar for Print, Share, Thermal, and Export
            ReportPreviewActionBar(
              hasPdf: state.generatedPdfBytes != null,
              isExporting: state.isExporting,
              onPrint: () {
                final bytes = state.generatedPdfBytes;
                if (bytes == null) return;
                Printing.layoutPdf(
                  name: '${state.selectedReportKey}_report',
                  onLayout: (_) async => Uint8List.fromList(bytes),
                );
              },
              onShare: () {
                final bytes = state.generatedPdfBytes;
                if (bytes == null) return;
                Printing.sharePdf(
                  bytes: Uint8List.fromList(bytes),
                  filename: '${state.selectedReportKey}_report.pdf',
                );
              },
              onThermalPrint: cubit.printThermalReceipt,
              onExportFormat: (format) => cubit.exportAndSaveReport(
                reportKey: state.selectedReportKey,
                format: format,
              ),
            ),
          ],
        );
      },
    );
  }
}

String _localizedNotice(BuildContext context, DocumentCenterState state) {
  final l10n = context.l10n;
  return switch (state.reportNotice!) {
    DocumentCenterNotice.pdfFailure => l10n.documentReportPdfFailure,
    DocumentCenterNotice.thermalSuccess => l10n.documentThermalSuccessBytes(
      state.reportNoticeBytes ?? 0,
    ),
    DocumentCenterNotice.thermalFailure => l10n.documentThermalFailure,
  };
}
