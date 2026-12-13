import 'package:app_ui/app_ui.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';

import '../../locator.dart';
import '../bloc/package_settings_cubit.dart';

/// Generic screen that dynamically renders any [PackageSettingsSection]
/// registered in `core_settings` using `app_ui` components.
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
        return AppScaffold(
          title: section?.title ?? widget.packageId,
          body: switch (state.status) {
            PackageSettingsStatus.loading => const AppLoading(),
            _ when section == null => AppEmptyView(
              message: l10n.coreSettingsNoCompanies,
            ),
            _ => ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final field in section.fields) ...[
                  _buildField(field),
                  const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: l10n.coreSettingsReset,
                        variant: AppButtonVariant.outlined,
                        expand: true,
                        onPressed: () => context
                            .read<PackageSettingsCubit>()
                            .reset(widget.packageId),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppButton(
                        label: l10n.coreSettingsSave,
                        isLoading: state.status == PackageSettingsStatus.saving,
                        expand: true,
                        onPressed: () {
                          final payload = Map<String, Object?>.of(_draftValues);
                          for (final field in section.fields) {
                            final controller = _controllers[field.key];
                            if (controller == null) continue;
                            if (field.type == SettingsFieldType.number) {
                              payload[field.key] =
                                  num.tryParse(controller.text) ??
                                  field.defaultValue;
                            } else {
                              payload[field.key] = controller.text;
                            }
                          }
                          context.read<PackageSettingsCubit>().save(
                            widget.packageId,
                            payload,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          },
        );
      },
    );
  }

  Widget _buildField(SettingsFieldDefinition field) {
    return switch (field.type) {
      SettingsFieldType.text || SettingsFieldType.number => AppTextField(
        controller: _controllers.putIfAbsent(
          field.key,
          TextEditingController.new,
        ),
        label: field.label,
        hint: field.hint,
        keyboardType: field.type == SettingsFieldType.number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
      ),
      SettingsFieldType.toggle => SwitchListTile(
        title: Text(field.label),
        subtitle: field.hint == null ? null : Text(field.hint!),
        value:
            (_draftValues[field.key] ?? field.defaultValue) as bool? ?? false,
        onChanged: (value) {
          setState(() => _draftValues[field.key] = value);
        },
      ),
      SettingsFieldType.select => AppSelector<String>(
        label: field.label,
        hint: field.hint,
        value:
            (_draftValues[field.key] ?? field.defaultValue)?.toString(),
        items: field.options,
        itemLabel: (item) => item,
        onChanged: (value) {
          if (value != null) {
            setState(() => _draftValues[field.key] = value);
          }
        },
      ),
    };
  }
}
