import 'package:app_ui/app_ui.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

import '../../locator.dart';
import '../bloc/companies_cubit.dart';

/// Screen for creating companies, selecting active company, and adding
/// per-company currencies using `app_ui` components.
class CompaniesScreen extends StatelessWidget {
  /// Creates a [CompaniesScreen].
  const CompaniesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CompaniesCubit>(
      create: (_) => getIt<CompaniesCubit>()..load(),
      child: const _CompaniesView(),
    );
  }
}

class _CompaniesView extends StatelessWidget {
  const _CompaniesView();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.coreSettingsCompaniesSection,
      subtitle: l10n.coreSettingsCompaniesDesc,
      padding: EdgeInsets.zero,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateCompanyDialog(context),
        icon: const FaIcon(FontAwesomeIcons.plus, size: AppIconSize.sm),
        label: Text(l10n.coreSettingsCreateCompany),
      ),
      body: BlocConsumer<CompaniesCubit, CompaniesState>(
        listener: (context, state) {
          if (state.errorMessage case final message?) {
            AppSnackbar.show(
              context,
              message: message,
              variant: AppSnackbarVariant.error,
            );
          }
        },
        builder: (context, state) {
          if (state.status == CompaniesStatus.loading &&
              state.companies.isEmpty) {
            return const AppLoading();
          }
          if (state.companies.isEmpty) {
            return AppEmptyView(
              icon: FontAwesomeIcons.building,
              message: l10n.coreSettingsNoCompanies,
              action: AppButton(
                label: l10n.coreSettingsCreateCompany,
                icon: FontAwesomeIcons.plus,
                onPressed: () => _showCreateCompanyDialog(context),
              ),
            );
          }

          return AppPageLayout.settings(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < state.companies.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.md),
                  _CompanyCard(
                    company: state.companies[i],
                    isActive: state.activeCompany?.id == state.companies[i].id,
                  ),
                ],
                const SizedBox(height: 80),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showCreateCompanyDialog(BuildContext context) {
    final cubit = context.read<CompaniesCubit>();
    return showDialog<void>(
      context: context,
      builder: (_) => _CreateCompanyDialog(cubit: cubit),
    );
  }
}

class _CreateCompanyDialog extends StatefulWidget {
  const _CreateCompanyDialog({required this.cubit});

  final CompaniesCubit cubit;

  @override
  State<_CreateCompanyDialog> createState() => _CreateCompanyDialogState();
}

class _CreateCompanyDialogState extends State<_CreateCompanyDialog> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.coreSettingsCreateCompany),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(
            controller: _nameController,
            label: l10n.coreSettingsCompanyName,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _codeController,
            label: l10n.coreSettingsCompanyCode,
          ),
        ],
      ),
      actions: [
        AppButton(
          label: MaterialLocalizations.of(context).cancelButtonLabel,
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: l10n.coreSettingsCreateCompany,
          onPressed: () {
            final name = _nameController.text;
            final code = _codeController.text;
            Navigator.of(context).pop();
            widget.cubit.createCompany(name: name, code: code);
          },
        ),
      ],
    );
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({
    required this.company,
    required this.isActive,
  });

  final Company company;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CompaniesCubit>();
    final colorScheme = context.colorScheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                alignment: Alignment.center,
                child: FaIcon(
                  FontAwesomeIcons.building,
                  size: AppIconSize.md,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      company.name,
                      style: AppTypography.cardTitle(context.textTheme),
                    ),
                    if (company.code case final code? when code.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        code,
                        style: AppTypography.caption(
                          context.textTheme,
                        )?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FaIcon(
                        FontAwesomeIcons.circleCheck,
                        size: AppIconSize.xs,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        l10n.coreSettingsActiveBadge,
                        style: AppTypography.label(context.textTheme)?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                AppButton(
                  label: l10n.coreSettingsSetActive,
                  variant: AppButtonVariant.tonal,
                  size: AppButtonSize.small,
                  onPressed: () => cubit.setActiveCompany(company.id),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final currency in company.currencies)
                ActionChip(
                  avatar: FaIcon(
                    currency.isDefault
                        ? FontAwesomeIcons.solidStar
                        : FontAwesomeIcons.coins,
                    size: AppIconSize.xs,
                    color: currency.isDefault
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  label: Text(
                    '${currency.code} (${currency.symbol}) · '
                    '${currency.exchangeRate}',
                  ),
                  onPressed: currency.isDefault
                      ? null
                      : () => cubit.setDefaultCurrency(
                          companyId: company.id,
                          currencyId: currency.id,
                        ),
                ),
              ActionChip(
                avatar: const FaIcon(
                  FontAwesomeIcons.plus,
                  size: AppIconSize.xs,
                ),
                label: Text(l10n.coreSettingsAddCurrency),
                onPressed: () => _showAddCurrencyDialog(context, company.id),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCurrencyDialog(
    BuildContext context,
    String companyId,
  ) {
    final cubit = context.read<CompaniesCubit>();
    return showDialog<void>(
      context: context,
      builder: (_) => _AddCurrencyDialog(cubit: cubit, companyId: companyId),
    );
  }
}

class _AddCurrencyDialog extends StatefulWidget {
  const _AddCurrencyDialog({
    required this.cubit,
    required this.companyId,
  });

  final CompaniesCubit cubit;
  final String companyId;

  @override
  State<_AddCurrencyDialog> createState() => _AddCurrencyDialogState();
}

class _AddCurrencyDialogState extends State<_AddCurrencyDialog> {
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  final _symbolController = TextEditingController();
  final _rateController = TextEditingController(text: '1.0');

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _symbolController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.coreSettingsAddCurrency),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: _codeController,
              label: l10n.coreSettingsCurrencyCode,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _nameController,
              label: l10n.coreSettingsCurrencyName,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _symbolController,
              label: l10n.coreSettingsCurrencySymbol,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _rateController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              label: l10n.coreSettingsExchangeRate,
            ),
          ],
        ),
      ),
      actions: [
        AppButton(
          label: MaterialLocalizations.of(context).cancelButtonLabel,
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: l10n.coreSettingsAddCurrency,
          onPressed: () {
            final code = _codeController.text;
            final name = _nameController.text;
            final symbol = _symbolController.text;
            final rate = double.tryParse(_rateController.text) ?? 1.0;
            Navigator.of(context).pop();
            widget.cubit.addCurrency(
              companyId: widget.companyId,
              code: code,
              name: name,
              symbol: symbol,
              exchangeRate: rate,
            );
          },
        ),
      ],
    );
  }
}
