import 'package:app_ui/app_ui.dart';
import 'package:core_settings/core_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateCompanyDialog(context),
        icon: const Icon(Icons.add_business_outlined),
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
              message: l10n.coreSettingsNoCompanies,
              action: AppButton(
                label: l10n.coreSettingsCreateCompany,
                onPressed: () => _showCreateCompanyDialog(context),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: state.companies.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final company = state.companies[index];
              final isActive = state.activeCompany?.id == company.id;
              return _CompanyCard(company: company, isActive: isActive);
            },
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
          const SizedBox(height: AppSpacing.sm),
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

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  company.code == null
                      ? company.name
                      : '${company.name} (${company.code})',
                  style: AppTypography.cardTitle(context.textTheme),
                ),
              ),
              if (isActive)
                Chip(label: Text(l10n.coreSettingsActiveBadge))
              else
                AppButton(
                  label: l10n.coreSettingsSetActive,
                  variant: AppButtonVariant.text,
                  size: AppButtonSize.small,
                  onPressed: () => cubit.setActiveCompany(company.id),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final currency in company.currencies)
                ActionChip(
                  avatar: currency.isDefault
                      ? const Icon(Icons.star, size: AppIconSize.sm)
                      : null,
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
                avatar: const Icon(Icons.add, size: AppIconSize.sm),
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
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _nameController,
              label: l10n.coreSettingsCurrencyName,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _symbolController,
              label: l10n.coreSettingsCurrencySymbol,
            ),
            const SizedBox(height: AppSpacing.sm),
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
