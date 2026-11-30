import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localization/localization.dart';

/// Interactive UI component dynamically presenting the import guidelines,
/// step-by-step instructions, and schema field references for a dataset.
class ImportSchemaReferenceCard extends StatefulWidget {
  const ImportSchemaReferenceCard({
    required this.definition,
    super.key,
    this.initiallyExpanded = false,
  });

  final ImportDefinition definition;
  final bool initiallyExpanded;

  @override
  State<ImportSchemaReferenceCard> createState() =>
      _ImportSchemaReferenceCardState();
}

class _ImportSchemaReferenceCardState extends State<ImportSchemaReferenceCard> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  void _copySampleCsv(BuildContext context) {
    final l10n = context.l10n;
    final columns = widget.definition.targetDefinition.columns
        .where((c) => c.isImportable && !c.isHidden)
        .toList();

    final headerRow = columns.map((c) => c.id).join(',');
    final exampleRow = columns
        .map((c) => c.exampleValue != null ? '"${c.exampleValue}"' : '""')
        .join(',');

    final sampleCsv = '$headerRow\n$exampleRow\n';

    Clipboard.setData(ClipboardData(text: sampleCsv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.documentImportSampleCsvCopied),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final columns = widget.definition.targetDefinition.columns
        .where((c) => c.isImportable && !c.isHidden)
        .toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.xs,
                horizontal: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.help_outline,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.documentImportGuideTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(
                    _isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded) ...[
            const Divider(height: AppSpacing.lg),

            // How import works section
            Text(
              l10n.documentImportHowItWorks,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildStepRow(
              context,
              icon: Icons.description_outlined,
              title: l10n.documentImportStep1Title,
              desc: l10n.documentImportStep1Desc,
            ),
            const SizedBox(height: AppSpacing.xs),
            _buildStepRow(
              context,
              icon: Icons.table_chart_outlined,
              title: l10n.documentImportStep2Title,
              desc: l10n.documentImportStep2Desc,
            ),
            const SizedBox(height: AppSpacing.xs),
            _buildStepRow(
              context,
              icon: Icons.rule_folder_outlined,
              title: l10n.documentImportStep3Title,
              desc: l10n.documentImportStep3Desc,
            ),
            const SizedBox(height: AppSpacing.xs),
            _buildStepRow(
              context,
              icon: Icons.bolt_outlined,
              title: l10n.documentImportStep4Title,
              desc: l10n.documentImportStep4Desc,
            ),

            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),

            // Supported fields schema section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.documentImportSupportedFields,
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _copySampleCsv(context),
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(l10n.documentImportSampleCsvButton),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            // Dynamic columns reference
            ...columns.map((col) => _buildColumnCard(context, col)),
          ],
        ],
      ),
    );
  }

  Widget _buildStepRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String desc,
  }) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colorScheme.secondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  desc,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColumnCard(BuildContext context, DocumentColumn col) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;

    final allAliases = <String>{
      ...col.supportedAliases,
      ...widget.definition.columnMappings.entries
          .where((e) => e.value.toLowerCase() == col.id.toLowerCase())
          .map((e) => e.key),
    }.toList();
    final colIdLabel = '(${col.id})';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: col.isRequired
              ? colorScheme.error.withValues(alpha: 0.3)
              : colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                col.label,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                colIdLabel,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
              ),
              const Spacer(),
              if (col.isRequired)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Text(
                    l10n.documentImportRequiredBadge,
                    style: TextStyle(
                      color: colorScheme.onErrorContainer,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Text(
                    l10n.documentImportOptionalBadge,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ),
              if (col.isUnique) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Text(
                    l10n.documentImportUniqueBadge,
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (col.description != null) ...[
            const SizedBox(height: 2),
            Text(
              col.description!,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                l10n.documentImportFieldType(col.type.name),
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (col.exampleValue != null) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    l10n.documentImportExample(col.exampleValue!),
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          if (allAliases.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              l10n.documentImportAliases(allAliases.join(', ')),
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.primary.withValues(alpha: 0.8),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
