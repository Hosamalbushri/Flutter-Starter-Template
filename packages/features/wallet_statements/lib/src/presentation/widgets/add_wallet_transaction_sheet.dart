import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../bloc/wallet_statements_bloc.dart';
import '../bloc/wallet_statements_event.dart';

/// Modal bottom sheet for adding a manual debit/credit transaction to an
/// existing or new point/subscriber account.
class AddWalletTransactionSheet extends StatefulWidget {
  const AddWalletTransactionSheet({
    super.key,
    required this.bloc,
    this.initialKind = AccountKind.subscriber,
    this.initialRawNumber,
    this.initialDisplayName,
    this.initialCurrency = 'ريال يمني',
  });

  final WalletStatementsBloc bloc;
  final AccountKind initialKind;
  final String? initialRawNumber;
  final String? initialDisplayName;
  final String initialCurrency;

  /// Opens the sheet using the [WalletStatementsBloc] from [context].
  static Future<void> show(
    BuildContext context, {
    AccountKind initialKind = AccountKind.subscriber,
    String? initialRawNumber,
    String? initialDisplayName,
    String initialCurrency = 'ريال يمني',
  }) {
    final bloc = context.read<WalletStatementsBloc>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddWalletTransactionSheet(
        bloc: bloc,
        initialKind: initialKind,
        initialRawNumber: initialRawNumber,
        initialDisplayName: initialDisplayName,
        initialCurrency: initialCurrency,
      ),
    );
  }

  @override
  State<AddWalletTransactionSheet> createState() =>
      _AddWalletTransactionSheetState();
}

class _AddWalletTransactionSheetState extends State<AddWalletTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  late AccountKind _accountKind;
  bool _isDebit = true;

  late final TextEditingController _numberController;
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _currencyController;
  late final TextEditingController _operationController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _accountKind = widget.initialKind == AccountKind.other
        ? AccountKind.subscriber
        : widget.initialKind;
    _numberController = TextEditingController(
      text: widget.initialRawNumber ?? '',
    );
    _nameController = TextEditingController(
      text: widget.initialDisplayName ?? '',
    );
    _amountController = TextEditingController();
    _currencyController = TextEditingController(text: widget.initialCurrency);
    _operationController = TextEditingController();
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _numberController.dispose();
    _nameController.dispose();
    _amountController.dispose();
    _currencyController.dispose();
    _operationController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    final debit = _isDebit ? amount : 0.0;
    final credit = _isDebit ? 0.0 : amount;
    final name = _nameController.text.trim();
    final note = _noteController.text.trim();
    final currency = _currencyController.text.trim();

    widget.bloc.add(
      WalletStatementsManualTxAdded(
        accountKind: _accountKind,
        rawNumber: _numberController.text.trim(),
        displayName: name.isEmpty ? null : name,
        debit: debit,
        credit: credit,
        currency: currency.isEmpty ? 'ريال يمني' : currency,
        operationLabel: _operationController.text.trim(),
        note: note.isEmpty ? null : note,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.walletStatementsAddTxTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.walletStatementsAccountTypeLabel,
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: Text(l10n.walletStatementsKindSubscriber),
                    selected: _accountKind == AccountKind.subscriber,
                    onSelected: (_) =>
                        setState(() => _accountKind = AccountKind.subscriber),
                  ),
                  ChoiceChip(
                    label: Text(l10n.walletStatementsKindPoint),
                    selected: _accountKind == AccountKind.point,
                    onSelected: (_) =>
                        setState(() => _accountKind = AccountKind.point),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _numberController,
                label: _accountKind == AccountKind.point
                    ? l10n.walletStatementsPointNumberLabel
                    : l10n.walletStatementsPhoneNumberLabel,
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.walletStatementsValidationNumberRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _nameController,
                label: l10n.walletStatementsAccountNameOptionalLabel,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.walletStatementsTxDirectionLabel,
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: Text(l10n.walletStatementsTxDebit),
                    selected: _isDebit,
                    onSelected: (_) => setState(() => _isDebit = true),
                  ),
                  ChoiceChip(
                    label: Text(l10n.walletStatementsTxCredit),
                    selected: !_isDebit,
                    onSelected: (_) => setState(() => _isDebit = false),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.walletStatementsCurrencyLabel,
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final preset in [
                    l10n.walletStatementsCurrencyYer,
                    l10n.walletStatementsCurrencySar,
                    l10n.walletStatementsCurrencyUsd,
                  ])
                    ChoiceChip(
                      label: Text(preset),
                      selected: _currencyController.text.trim() == preset,
                      onSelected: (_) => setState(() {
                        _currencyController.text = preset;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: AppTextField(
                      controller: _amountController,
                      label: l10n.walletStatementsAmountLabel,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        final parsed = double.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed <= 0) {
                          return l10n.walletStatementsValidationAmountRequired;
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _currencyController,
                      label: l10n.walletStatementsCurrencyLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _operationController,
                label: l10n.walletStatementsOperationLabel,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.walletStatementsValidationOperationRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _noteController,
                label: l10n.walletStatementsNoteOptionalLabel,
                maxLines: 2,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l10n.walletStatementsSaveTxAction,
                expand: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
