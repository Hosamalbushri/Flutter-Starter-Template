import 'dart:convert';
import 'dart:typed_data';

import 'package:app_ui/app_ui.dart';
import 'package:core_settings/core_settings.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../locator.dart';
import '../bloc/package_settings_cubit.dart';

/// Generic screen that dynamically renders any [PackageSettingsSection]
/// registered in `core_settings` using `app_ui` components and
/// `AppPageLayout.settings` matching `SystemSettingsScreen`.
class DynamicPackageSettingsScreen extends StatelessWidget {
  /// Creates a [DynamicPackageSettingsScreen] for [packageId].
  const DynamicPackageSettingsScreen({super.key, required this.packageId});

  /// Identifier of the registered package whose settings are displayed.
  final String packageId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PackageSettingsCubit>(
      create: (_) => getIt<PackageSettingsCubit>()..loadPackage(packageId),
      child: _DynamicPackageSettingsView(packageId: packageId),
    );
  }
}

class _DynamicPackageSettingsView extends StatefulWidget {
  const _DynamicPackageSettingsView({required this.packageId});

  final String packageId;

  @override
  State<_DynamicPackageSettingsView> createState() =>
      _DynamicPackageSettingsViewState();
}

class _DynamicPackageSettingsViewState
    extends State<_DynamicPackageSettingsView> {
  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};
  final Map<String, Object?> _draftValues = <String, Object?>{};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _syncState(
    PackageSettingsSection section,
    Map<String, Object?> values,
  ) {
    _draftValues
      ..clear()
      ..addAll(values);
    for (final field in section.fields) {
      final raw = values[field.key] ?? field.defaultValue;
      if (field.type == SettingsFieldType.text ||
          field.type == SettingsFieldType.multiline ||
          field.type == SettingsFieldType.number) {
        final controller = _controllers.putIfAbsent(
          field.key,
          TextEditingController.new,
        );
        final text = raw?.toString() ?? '';
        if (controller.text != text) {
          controller.text = text;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<PackageSettingsCubit, PackageSettingsState>(
      listener: (context, state) {
        if (state.status == PackageSettingsStatus.loaded &&
            state.activeSection != null) {
          _syncState(state.activeSection!, state.values);
        }
        if (state.saved) {
          AppSnackbar.show(
            context,
            message: l10n.coreSettingsSavedMessage,
            variant: AppSnackbarVariant.success,
          );
        }
        if (state.errorMessage case final message?) {
          AppSnackbar.show(
            context,
            message: message,
            variant: AppSnackbarVariant.error,
          );
        }
      },
      builder: (context, state) {
        final section = state.activeSection;
        final lang = Localizations.localeOf(context).languageCode;
        return AppScaffold(
          title: section?.resolveTitle(lang) ?? widget.packageId,
          subtitle: section?.resolveSubtitle(lang),
          padding: EdgeInsets.zero,
          body: switch (state.status) {
            PackageSettingsStatus.loading => const AppLoading(),
            _ when section == null => AppEmptyView(
              message: l10n.coreSettingsNoCompanies,
            ),
            _ => _buildContent(context, state, section, l10n),
          },
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    PackageSettingsState state,
    PackageSettingsSection section,
    AppLocalizations l10n,
  ) {
    final textAndSelectFields = section.fields
        .where((f) => f.type != SettingsFieldType.toggle)
        .toList(growable: false);
    final toggleFields = section.fields
        .where((f) => f.type == SettingsFieldType.toggle)
        .toList(growable: false);

    return Column(
      children: [
        Expanded(
          child: AppPageLayout.settings(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (textAndSelectFields.isNotEmpty)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (
                          var i = 0;
                          i < textAndSelectFields.length;
                          i++
                        ) ...[
                          if (i > 0) const SizedBox(height: AppSpacing.md),
                          _buildField(textAndSelectFields[i]),
                        ],
                      ],
                    ),
                  ),
                if (textAndSelectFields.isNotEmpty && toggleFields.isNotEmpty)
                  const SizedBox(height: AppSpacing.lg),
                if (toggleFields.isNotEmpty)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < toggleFields.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _buildField(toggleFields[i]),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: context.colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: context.colorScheme.outlineVariant.withValues(
                    alpha: 0.4,
                  ),
                  width: AppBorderWidth.hairline,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: l10n.coreSettingsReset,
                    icon: FontAwesomeIcons.rotateLeft,
                    variant: AppButtonVariant.outlined,
                    expand: true,
                    onPressed: () => context.read<PackageSettingsCubit>().reset(
                      widget.packageId,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppButton(
                    label: l10n.coreSettingsSave,
                    icon: FontAwesomeIcons.floppyDisk,
                    isLoading: state.status == PackageSettingsStatus.saving,
                    expand: true,
                    onPressed: () => _submit(context, section),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _submit(BuildContext context, PackageSettingsSection section) {
    final payload = Map<String, Object?>.of(_draftValues);
    for (final field in section.fields) {
      final controller = _controllers[field.key];
      if (controller == null) continue;
      if (field.type == SettingsFieldType.number) {
        payload[field.key] =
            num.tryParse(controller.text) ?? field.defaultValue;
      } else {
        payload[field.key] = controller.text;
      }
    }
    context.read<PackageSettingsCubit>().save(widget.packageId, payload);
  }

  Widget _buildField(SettingsFieldDefinition field) {
    final lang = Localizations.localeOf(context).languageCode;
    final label = field.resolveLabel(lang);
    final hint = field.resolveHint(lang);
    return switch (field.type) {
      SettingsFieldType.text ||
      SettingsFieldType.multiline ||
      SettingsFieldType.number => AppTextField(
        controller: _controllers.putIfAbsent(
          field.key,
          TextEditingController.new,
        ),
        label: label,
        hint: hint,
        minLines: field.type == SettingsFieldType.multiline ? 3 : null,
        maxLines: field.type == SettingsFieldType.multiline ? 4 : 1,
        keyboardType: switch (field.type) {
          SettingsFieldType.number => const TextInputType.numberWithOptions(
            decimal: true,
          ),
          SettingsFieldType.multiline => TextInputType.multiline,
          _ => TextInputType.text,
        },
      ),
      SettingsFieldType.toggle => SwitchListTile(
        title: Text(label, style: AppTypography.body(context.textTheme)),
        subtitle: hint == null ? null : Text(hint),
        value:
            (_draftValues[field.key] ?? field.defaultValue) as bool? ?? false,
        onChanged: (value) {
          setState(() => _draftValues[field.key] = value);
        },
      ),
      SettingsFieldType.select => () {
        final raw = (_draftValues[field.key] ?? field.defaultValue)?.toString();
        final fallback = field.defaultValue?.toString();
        final selected = field.options.contains(raw)
            ? raw
            : (field.options.contains(fallback)
                  ? fallback
                  : (field.options.isNotEmpty ? field.options.first : null));
        return AppSelector<String>(
          label: label,
          hint: hint,
          value: selected,
          items: field.options,
          itemLabel: (item) => item,
          onChanged: (value) {
            if (value != null) {
              setState(() => _draftValues[field.key] = value);
            }
          },
        );
      }(),
      SettingsFieldType.image => _buildImageField(field, label),
      SettingsFieldType.font => _buildFontField(field, label),
    };
  }

  Widget _buildFontField(SettingsFieldDefinition field, String label) {
    final current =
        (_draftValues[field.key] ?? field.defaultValue)?.toString() ?? '';
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.label(context.textTheme)),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: isDark
              ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.45)
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            onTap: () async {
              final picked = await showAppFontPickerSheet(
                context,
                selected: current,
                presetFonts: field.options,
                title: label,
              );
              if (picked != null && mounted) {
                setState(() => _draftValues[field.key] = picked);
              }
            },
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  width: AppBorderWidth.hairline,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'Aa',
                      style: AppTypography.cardTitle(context.textTheme)
                          ?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current.isEmpty
                              ? (isRtl ? 'الخط الافتراضي' : 'Default Font')
                              : current,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.cardTitle(context.textTheme),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isRtl
                              ? 'تصفح الخطوط المدمجة ومكتبة Google Fonts'
                              : 'Browse built-in & Google Fonts',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption(context.textTheme)
                              ?.copyWith(
                                color: context.semanticColors.mutedForeground,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FaIcon(
                    isRtl
                        ? FontAwesomeIcons.chevronLeft
                        : FontAwesomeIcons.chevronRight,
                    size: 13,
                    color: context.semanticColors.mutedForeground,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImageField(SettingsFieldDefinition field, String label) {
    final encoded =
        (_draftValues[field.key] ?? field.defaultValue)?.toString() ?? '';
    final bytes = encoded.isEmpty ? null : _tryDecodeBase64(encoded);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: context.colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.cardTitle(context.textTheme)),
          const SizedBox(height: AppSpacing.sm),
          if (bytes != null) ...[
            Center(
              child: Image.memory(
                bytes,
                height: 72,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: label,
                  icon: FontAwesomeIcons.image,
                  variant: AppButtonVariant.outlined,
                  expand: true,
                  onPressed: () async {
                    final files = await FilePicker.pickFiles(
                      type: FileType.image,
                    );
                    if (files.isEmpty) return;
                    final pickedBytes = await files.first.readAsBytes();
                    if (mounted) {
                      setState(() {
                        _draftValues[field.key] = base64Encode(pickedBytes);
                      });
                    }
                  },
                ),
              ),
              if (bytes != null) ...[
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  label: l10nOrClear(context),
                  icon: FontAwesomeIcons.trashCan,
                  variant: AppButtonVariant.text,
                  onPressed: () {
                    setState(() => _draftValues[field.key] = '');
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static String l10nOrClear(BuildContext context) =>
      MaterialLocalizations.of(context).deleteButtonTooltip;

  static Uint8List? _tryDecodeBase64(String raw) {
    try {
      return base64Decode(raw);
    } on Object {
      return null;
    }
  }
}
