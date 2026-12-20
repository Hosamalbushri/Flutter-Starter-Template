import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:wallet_statement_ledger/wallet_statement_ledger.dart';

import '../bloc/wallet_statements_bloc.dart';
import '../bloc/wallet_statements_event.dart';
import '../bloc/wallet_statements_state.dart';
import '../widgets/add_wallet_transaction_sheet.dart';
import '../widgets/reassign_transaction_sheet.dart';

/// Detail screen displaying a single counterparty's statement lines,
/// supporting currency switching inside the account, manual transaction entry,
/// single/multi-select transaction reassignment, and PDF/CSV/XLSX export.
class AccountStatementDetailScreen extends StatefulWidget {
  const AccountStatementDetailScreen({
    super.key,
    required this.statement,
    this.allAccountStatements = const [],
  });

  final AccountStatement statement;
  final List<AccountStatement> allAccountStatements;

  @override
  State<AccountStatementDetailScreen> createState() =>
      _AccountStatementDetailScreenState();
}

class _AccountStatementDetailScreenState
    extends State<AccountStatementDetailScreen> {
  static const AccountStatementExporter _exporter = AccountStatementExporter();

  late String _selectedCurrency;
  bool _selectionMode = false;
  final Set<String> _selectedKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _selectedCurrency = widget.statement.currency;
  }

  String _dedupKey(AccountStatementLine line) =>
      '${line.referenceNumber.trim()}::${line.currency.trim()}';

  Future<void> _openPreview(
    BuildContext context,
    AccountStatement activeStatement,
  ) async {
    final dataset = _exporter.buildDataset(activeStatement);
    final definition = _exporter.buildReportDefinition(
      activeStatement,
      dataset,
    );
    await UnifiedPrintHelper.openPreview(
      context,
      config: UnifiedPrintConfig(
        title: activeStatement.account.displayName,
        fileNamePrefix: 'statement_${activeStatement.account.normalizedId}',
        reportDefinition: definition,
        dataset: dataset,
        maxPreviewRows: 50,
        pdfOptions: const PdfReportOptions(
          margin: 24.0,
          headerFontSize: 9.0,
          bodyFontSize: 8.5,
        ),
      ),
    );
  }

  WalletStatementsBloc? _maybeWatchBloc(BuildContext context) {
    try {
      return context.watch<WalletStatementsBloc>();
    } catch (_) {
      return null;
    }
  }

  List<AccountStatement> _resolveAccountStatements(WalletStatementsBloc? bloc) {
    final blocState = bloc?.state;
    if (blocState is WalletStatementsLoaded) {
      final matches = blocState.snapshot.statements
          .where((s) => s.account.key == widget.statement.account.key)
          .toList();
      if (matches.isNotEmpty) return matches;
    }
    if (widget.allAccountStatements.isNotEmpty) {
      return widget.allAccountStatements;
    }
    return [widget.statement];
  }

  void _toggleLineSelection(AccountStatementLine line) {
    final key = _dedupKey(line);
    setState(() {
      _selectionMode = true;
      if (_selectedKeys.contains(key)) {
        _selectedKeys.remove(key);
        if (_selectedKeys.isEmpty) {
          _selectionMode = false;
        }
      } else {
        _selectedKeys.add(key);
      }
    });
  }

  void _toggleSelectAll(AccountStatement activeStatement) {
    final allKeys = activeStatement.lines.map(_dedupKey).toSet();
    setState(() {
      _selectionMode = true;
      if (_selectedKeys.length == allKeys.length && allKeys.isNotEmpty) {
        _selectedKeys.clear();
      } else {
        _selectedKeys
          ..clear()
          ..addAll(allKeys);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedKeys.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final successColor = context.semanticColors.success;
    final bloc = _maybeWatchBloc(context);

    final blocState = bloc?.state;
    final isLoading =
        blocState is WalletStatementsLoading ||
        (blocState is WalletStatementsLoaded && blocState.isQuerying);

    final accountStatements = _resolveAccountStatements(bloc);
    final activeStatement = accountStatements.firstWhere(
      (s) => s.currency == _selectedCurrency,
      orElse: () => accountStatements.first,
    );

    final selectedLines = activeStatement.lines
        .where((l) => _selectedKeys.contains(_dedupKey(l)))
        .toList();

    final scaffold = AppScaffold(
      title: _selectionMode
          ? l10n.walletStatementsSelectedCount(_selectedKeys.length)
          : activeStatement.account.displayName,
      subtitle: _selectionMode
          ? null
          : '${activeStatement.account.normalizedId} • ${activeStatement.currency}',
      padding: EdgeInsets.zero,
      actions: _selectionMode
          ? [
              IconButton(
                tooltip: l10n.walletStatementsSelectAllTooltip,
                icon: const Icon(Icons.select_all),
                onPressed: () => _toggleSelectAll(activeStatement),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: _exitSelectionMode,
              ),
            ]
          : [
              PopupMenuButton<String>(
                icon: const FaIcon(
                  FontAwesomeIcons.ellipsisVertical,
                  size: AppIconSize.md,
                ),
                onSelected: (action) {
                  switch (action) {
                    case 'export_pdf':
                      _openPreview(context, activeStatement);
                    case 'add_tx':
                      AddWalletTransactionSheet.show(
                        context,
                        initialKind: activeStatement.account.kind,
                        initialRawNumber: activeStatement.account.normalizedId,
                        initialDisplayName: activeStatement.account.displayName,
                        initialCurrency: activeStatement.currency,
                      );
                    case 'select_multiple':
                      setState(() => _selectionMode = true);
                  }
                },
                itemBuilder: (menuCtx) => [
                  PopupMenuItem<String>(
                    value: 'export_pdf',
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.filePdf,
                          size: AppIconSize.sm,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(l10n.walletStatementsExportPdf)),
                      ],
                    ),
                  ),
                  if (bloc != null)
                    PopupMenuItem<String>(
                      value: 'add_tx',
                      child: Row(
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.plus,
                            size: AppIconSize.sm,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(l10n.walletStatementsAddTxTooltip),
                          ),
                        ],
                      ),
                    ),
                  if (bloc != null && activeStatement.lines.isNotEmpty)
                    PopupMenuItem<String>(
                      value: 'select_multiple',
                      child: Row(
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.listCheck,
                            size: AppIconSize.sm,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              l10n.walletStatementsSelectMultipleTooltip,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
      body: isLoading
          ? _AccountDetailSkeletonBody(
              showCurrencyTabs: accountStatements.length > 1,
            )
          : Column(
              children: [
                if (accountStatements.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      0,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final stmt in accountStatements) ...[
                            ChoiceChip(
                              label: Text(stmt.currency),
                              selected:
                                  stmt.currency == activeStatement.currency,
                              onSelected: (selected) {
                                if (!selected) return;
                                setState(() {
                                  _selectedCurrency = stmt.currency;
                                  _selectionMode = false;
                                  _selectedKeys.clear();
                                });
                              },
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: AppCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _TotalCol(
                          label: l10n.walletStatementsTotalDebit,
                          value: AccountNormalizer.formatAmount(
                            activeStatement.totalDebit,
                          ),
                          color: context.colorScheme.error,
                        ),
                        _TotalCol(
                          label: l10n.walletStatementsTotalCredit,
                          value: AccountNormalizer.formatAmount(
                            activeStatement.totalCredit,
                          ),
                          color: successColor,
                        ),
                        _TotalCol(
                          label: l10n.walletStatementsNetBalance(
                            activeStatement.currency,
                          ),
                          value: AccountNormalizer.formatAmount(
                            activeStatement.netBalance,
                          ),
                          color: context.colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      bloc?.add(const WalletStatementsLoadRequested());
                    },
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      itemCount: activeStatement.lines.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final line = activeStatement.lines[index];
                        final isCredit = line.credit > 0;
                        final amount = isCredit ? line.credit : line.debit;
                        final key = _dedupKey(line);
                        final isSelected = _selectedKeys.contains(key);

                        return GestureDetector(
                          onLongPress: bloc != null
                              ? () => _toggleLineSelection(line)
                              : null,
                          child: AppCard(
                            onTap: _selectionMode && bloc != null
                                ? () => _toggleLineSelection(line)
                                : null,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.md,
                            ),
                            child: Row(
                              children: [
                                if (_selectionMode && bloc != null) ...[
                                  Checkbox(
                                    value: isSelected,
                                    onChanged: (_) =>
                                        _toggleLineSelection(line),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${line.operationLabel}${line.note != null ? ' — ${line.note}' : ''}',
                                        style: context.textTheme.titleSmall,
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        '${line.timestamp.day}/${line.timestamp.month}/${line.timestamp.year} '
                                        '(${line.timestamp.hour.toString().padLeft(2, '0')}:'
                                        '${line.timestamp.minute.toString().padLeft(2, '0')}) • '
                                        '${l10n.walletStatementsReference(line.referenceNumber)}',
                                        style: context.textTheme.bodySmall
                                            ?.copyWith(
                                              color: context
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${isCredit ? '+' : '-'}${AccountNormalizer.formatAmount(amount)}',
                                      style: context.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: isCredit
                                                ? successColor
                                                : context.colorScheme.error,
                                          ),
                                    ),
                                    Text(
                                      l10n.walletStatementsRunningBalance(
                                        AccountNormalizer.formatAmount(
                                          line.runningBalance,
                                        ),
                                      ),
                                      style: context.textTheme.labelSmall
                                          ?.copyWith(
                                            color: context
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                                if (bloc != null && !_selectionMode) ...[
                                  const SizedBox(width: AppSpacing.xs),
                                  IconButton(
                                    tooltip:
                                        l10n.walletStatementsReassignTooltip,
                                    icon: const Icon(Icons.swap_horiz),
                                    onPressed: () =>
                                        ReassignTransactionSheet.show(
                                          context,
                                          sourceStatement: activeStatement,
                                          lines: [line],
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                if (_selectionMode && bloc != null && selectedLines.isNotEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: AppButton(
                        label: l10n.walletStatementsMoveSelectedAction(
                          selectedLines.length,
                        ),
                        expand: true,
                        onPressed: () => ReassignTransactionSheet.show(
                          context,
                          sourceStatement: activeStatement,
                          lines: selectedLines,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );

    if (bloc == null) return scaffold;

    return BlocListener<WalletStatementsBloc, WalletStatementsState>(
      listenWhen: (prev, curr) =>
          curr is WalletStatementsLoaded &&
          curr.effect != null &&
          (prev is! WalletStatementsLoaded ||
              prev.effect?.id != curr.effect?.id),
      listener: (context, state) {
        if (state is! WalletStatementsLoaded) return;
        if (state.effect is WalletStatementsTxReassignedEffect) {
          _exitSelectionMode();
          final stillExists = state.snapshot.statements.any(
            (s) => s.account.key == widget.statement.account.key,
          );
          if (!stillExists && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        }
      },
      child: scaffold,
    );
  }
}

class _AccountDetailSkeletonBody extends StatelessWidget {
  const _AccountDetailSkeletonBody({required this.showCurrencyTabs});

  final bool showCurrencyTabs;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonList(
      itemCount: 6,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showCurrencyTabs)
            const AppSkeletonTabs(
              tabCount: 3,
              tabWidths: [72, 82, 72],
              height: 32,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
            ),
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: AppSkeletonCard(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _SkeletonTotalCol(),
                  _SkeletonTotalCol(),
                  _SkeletonTotalCol(),
                ],
              ),
            ),
          ),
        ],
      ),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, index) => _DetailLineSkeletonCard(index: index),
    );
  }
}

class _SkeletonTotalCol extends StatelessWidget {
  const _SkeletonTotalCol();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        AppSkeleton.line(width: 52, height: 11),
        SizedBox(height: AppSpacing.xs),
        AppSkeleton.line(width: 72, height: 15),
      ],
    );
  }
}

class _DetailLineSkeletonCard extends StatelessWidget {
  const _DetailLineSkeletonCard({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final titleWidth = switch (index % 3) {
      0 => 156.0,
      1 => 128.0,
      _ => 176.0,
    };
    final subtitleWidth = switch (index % 3) {
      0 => 184.0,
      1 => 160.0,
      _ => 172.0,
    };
    final amountWidth = index.isEven ? 74.0 : 62.0;

    return AppSkeletonCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton.line(width: titleWidth, height: 14),
                const SizedBox(height: AppSpacing.xs),
                AppSkeleton.line(width: subtitleWidth, height: 11),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppSkeleton.line(width: amountWidth, height: 14),
              const SizedBox(height: AppSpacing.xs),
              const AppSkeleton.line(width: 56, height: 11),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          const AppSkeleton.circle(size: 28),
        ],
      ),
    );
  }
}

class _TotalCol extends StatelessWidget {
  const _TotalCol({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: context.textTheme.labelSmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
