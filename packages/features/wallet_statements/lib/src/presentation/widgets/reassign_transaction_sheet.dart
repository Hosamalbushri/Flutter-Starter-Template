import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../bloc/wallet_statements_bloc.dart';
import '../bloc/wallet_statements_event.dart';

/// Modal bottom sheet for moving/reassigning one or more transactions from
/// their current account to another existing account or a newly created
/// point/subscriber account.
class ReassignTransactionSheet extends StatefulWidget {
  const ReassignTransactionSheet({
    super.key,
    required this.bloc,
    required this.sourceStatement,
    required this.lines,
  });

  final WalletStatementsBloc bloc;
  final AccountStatement sourceStatement;
  final List<AccountStatementLine> lines;

  /// Opens the sheet using the [WalletStatementsBloc] from [context].
  static Future<void> show(
    BuildContext context, {
    required AccountStatement sourceStatement,
    required List<AccountStatementLine> lines,
  }) {
    final bloc = context.read<WalletStatementsBloc>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReassignTransactionSheet(
        bloc: bloc,
        sourceStatement: sourceStatement,
        lines: lines,
      ),
    );
  }

  @override
  State<ReassignTransactionSheet> createState() =>
      _ReassignTransactionSheetState();
}

class _ReassignTransactionSheetState extends State<ReassignTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _useExistingAccount = true;
  bool _loadingCandidates = false;
  List<AccountStatement> _candidates = const [];
  AccountStatement? _selectedAccount;

  AccountKind _newKind = AccountKind.subscriber;
  final _numberController = TextEditingController();
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchCandidates('');
  }

  @override
  void dispose() {
    _numberController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _searchCandidates(String query) async {
    setState(() => _loadingCandidates = true);
    try {
      final results = await widget.bloc.searchCandidateAccounts(query);
      if (!mounted) return;
      final seenKeys = <String>{};
      final filtered = <AccountStatement>[];
      for (final s in results) {
        if (s.account.key == widget.sourceStatement.account.key) continue;
        if (seenKeys.add(s.account.key)) {
          filtered.add(s);
        }
      }
      setState(() {
        _candidates = filtered;
        if (_selectedAccount != null &&
            !filtered.any(
              (s) => s.account.key == _selectedAccount!.account.key,
            )) {
          _selectedAccount = null;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _loadingCandidates = false);
      }
    }
  }

  void _submit() {
    final dedupKeys = widget.lines
        .map((l) => '${l.referenceNumber.trim()}::${l.currency.trim()}')
        .toList();
    if (dedupKeys.isEmpty) return;

    if (_useExistingAccount) {
      final target = _selectedAccount;
      if (target == null) return;
      widget.bloc.add(
        WalletStatementsTxReassigned(
          deduplicationKeys: dedupKeys,
          targetKind: target.account.kind,
          targetRawNumber: target.account.normalizedId,
          targetDisplayName: target.account.displayName,
        ),
      );
      Navigator.of(context).pop();
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;
    final name = _nameController.text.trim();
    widget.bloc.add(
      WalletStatementsTxReassigned(
        deduplicationKeys: dedupKeys,
        targetKind: _newKind,
        targetRawNumber: _numberController.text.trim(),
        targetDisplayName: name.isEmpty ? null : name,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final String summaryText;
    if (widget.lines.length == 1) {
      final line = widget.lines.first;
      final amount = line.debit > 0 ? line.debit : line.credit;
      summaryText =
          '${line.operationLabel} • ${amount.toStringAsFixed(2)} ${line.currency}';
    } else {
      summaryText = l10n.walletStatementsReassignBatchSummary(
        widget.lines.length,
        widget.sourceStatement.currency,
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.walletStatementsReassignTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(
              l10n.walletStatementsReassignFromLabel(
                widget.sourceStatement.account.displayName,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(summaryText, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                ChoiceChip(
                  label: Text(l10n.walletStatementsReassignExistingTab),
                  selected: _useExistingAccount,
                  onSelected: (_) => setState(() => _useExistingAccount = true),
                ),
                ChoiceChip(
                  label: Text(l10n.walletStatementsReassignNewTab),
                  selected: !_useExistingAccount,
                  onSelected: (_) =>
                      setState(() => _useExistingAccount = false),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (_useExistingAccount) ...[
              AppSearchField(
                hint: l10n.walletStatementsSearchAccountHint,
                debounceDuration: const Duration(milliseconds: 250),
                onChanged: _searchCandidates,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_loadingCandidates)
                AppSkeletonList(
                  itemCount: 3,
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (_, _) => const AppSkeletonCard(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        AppSkeleton.circle(size: 32),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppSkeleton.line(width: 132, height: 13),
                              SizedBox(height: AppSpacing.xxs),
                              AppSkeleton.line(width: 96, height: 11),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_candidates.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(
                    child: Text(
                      l10n.walletStatementsNoMatchingAccounts,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _candidates.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final candidate = _candidates[index];
                      final isSelected =
                          _selectedAccount?.account.key ==
                          candidate.account.key;
                      return AppCard(
                        onTap: () =>
                            setState(() => _selectedAccount = candidate),
                        child: Container(
                          decoration: isSelected
                              ? BoxDecoration(
                                  border: Border.all(
                                    color: theme.colorScheme.primary,
                                    width: 1.5,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                )
                              : null,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      candidate.account.displayName,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      candidate.account.normalizedId,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle,
                                  color: theme.colorScheme.primary,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ] else
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSelector<AccountKind>(
                      label: l10n.walletStatementsAccountTypeLabel,
                      value: _newKind,
                      items: const [AccountKind.subscriber, AccountKind.point],
                      itemLabel: (k) => k == AccountKind.point
                          ? l10n.walletStatementsKindPoint
                          : l10n.walletStatementsKindSubscriber,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _newKind = value);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _numberController,
                      label: _newKind == AccountKind.point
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
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.walletStatementsReassignAction,
              expand: true,
              onPressed: _useExistingAccount && _selectedAccount == null
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
