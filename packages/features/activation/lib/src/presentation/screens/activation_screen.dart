import 'package:app_ui/app_ui.dart';
import 'package:architecture/architecture.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/entities/activation.dart';
import '../../locator.dart';
import '../bloc/activation_cubit.dart';
import '../bloc/activation_state.dart';

/// Subscription, usage limits, and license key activation screen.
class ActivationScreen extends StatelessWidget {
  const ActivationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = SessionScope.maybeOf(context)?.currentUser?.id ?? 'guest';
    return BlocProvider<ActivationCubit>(
      create: (_) => getIt<ActivationCubit>()..load(userId),
      child: _ActivationView(userId: userId),
    );
  }
}

class _ActivationView extends StatefulWidget {
  const _ActivationView({required this.userId});

  final String userId;

  @override
  State<_ActivationView> createState() => _ActivationViewState();
}

class _ActivationViewState extends State<_ActivationView> {
  final TextEditingController _keyController = TextEditingController();

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _pasteKey() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    _keyController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AppScaffold(
      title: l10n.activationTitle,
      actions: [
        IconButton(
          tooltip: l10n.activationRefresh,
          icon: const Icon(Icons.refresh),
          onPressed: () => context.read<ActivationCubit>().load(widget.userId),
        ),
      ],
      body: BlocConsumer<ActivationCubit, ActivationState>(
        listener: (context, state) {
          if (state.redeemSucceeded) {
            _keyController.clear();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.activationRedeemSuccess)),
            );
          } else if (state.failure != null && !state.isLoading) {
            final message = switch (state.failure) {
              InvalidLicenseKeyFailure() ||
              LicenseExpiredFailure() => l10n.activationRedeemInvalid,
              final Failure f => f.message,
              null => '',
            };
            if (message.isNotEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(message)),
              );
            }
          }
        },
        builder: (context, state) {
          if (state.isLoading) {
            return const AppLoading();
          }

          final snapshot = state.snapshot;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _PlanHeroCard(snapshot: snapshot),
              const SizedBox(height: AppSpacing.md),
              _UsageLimitsCard(snapshot: snapshot),
              const SizedBox(height: AppSpacing.md),
              _PaidFeaturesCard(snapshot: snapshot),
              const SizedBox(height: AppSpacing.md),
              _DeviceAndRedeemCard(
                deviceCode: state.deviceCode,
                controller: _keyController,
                isRedeeming: state.isRedeeming,
                onPaste: _pasteKey,
                onRedeem: () => context.read<ActivationCubit>().redeemKey(
                  userId: widget.userId,
                  licenseKey: _keyController.text,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          );
        },
      ),
    );
  }
}

class _PlanHeroCard extends StatelessWidget {
  const _PlanHeroCard({required this.snapshot});

  final EntitlementsSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final planLabel = switch (snapshot.plan) {
      SubscriptionPlan.free => l10n.activationPlanFree,
      SubscriptionPlan.pro => l10n.activationPlanPro,
      SubscriptionPlan.enterprise => l10n.activationPlanEnterprise,
    };

    final (startColor, endColor, foregroundColor, icon) = switch (snapshot.plan) {
      SubscriptionPlan.free => (
        colorScheme.surfaceContainerHigh,
        colorScheme.surfaceContainer,
        colorScheme.onSurface,
        Icons.workspace_premium_outlined,
      ),
      SubscriptionPlan.pro => (
        colorScheme.primary,
        colorScheme.primary.withValues(alpha: 0.82),
        colorScheme.onPrimary,
        Icons.workspace_premium,
      ),
      SubscriptionPlan.enterprise => (
        colorScheme.tertiary,
        colorScheme.primary,
        colorScheme.onTertiary,
        Icons.verified,
      ),
    };

    final expiryText = snapshot.expiresAt != null
        ? l10n.activationExpiresOn(
            snapshot.expiresAt!
                .toLocal()
                .toIso8601String()
                .split('T')
                .first,
          )
        : l10n.activationLifetime;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [startColor, endColor],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: snapshot.plan == SubscriptionPlan.free
            ? Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              )
            : null,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.activationCurrentPlan,
            style: theme.textTheme.labelMedium?.copyWith(
              color: foregroundColor.withValues(alpha: 0.82),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(icon, color: foregroundColor, size: 28),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  planLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            expiryText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: foregroundColor.withValues(alpha: 0.88),
            ),
          ),
          if (snapshot.isOfflineGraceActive) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: foregroundColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                l10n.activationOfflineGrace,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UsageLimitsCard extends StatelessWidget {
  const _UsageLimitsCard({required this.snapshot});

  final EntitlementsSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final session = SessionScope.maybeOf(context);
    final accountsCount = session?.accounts.length ?? 0;
    final multiAccountUnlocked = snapshot.hasFeature(PaidFeature.multiAccount);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.activationUsageLimits,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            QuotaUsageBanner(
              quotaKey: QuotaKey.bookmarks,
              label: l10n.activationBookmarksQuota,
              unlimitedLabel: l10n.activationUnlimited,
              upgradeLabel: l10n.activationUpgradeButton,
            ),
            const SizedBox(height: AppSpacing.sm),
            QuotaUsageBanner(
              quotaKey: QuotaKey.collections,
              label: l10n.activationCollectionsQuota,
              unlimitedLabel: l10n.activationUnlimited,
              upgradeLabel: l10n.activationUpgradeButton,
            ),
            const SizedBox(height: AppSpacing.sm),
            QuotaUsageBanner(
              quotaKey: QuotaKey.documents,
              label: l10n.activationDocumentsQuota,
              unlimitedLabel: l10n.activationUnlimited,
              upgradeLabel: l10n.activationUpgradeButton,
            ),
            if (session != null) ...[
              const SizedBox(height: AppSpacing.sm),
              _AccountsQuotaTile(
                used: accountsCount,
                limit: multiAccountUnlocked
                    ? QuotaStatus.unlimited
                    : EntitlementsGuard.freeMaxAccounts,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AccountsQuotaTile extends StatelessWidget {
  const _AccountsQuotaTile({required this.used, required this.limit});

  final int used;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isUnlimited = limit < 0;
    final isExceeded = !isUnlimited && used >= limit;
    final progress = isUnlimited || limit == 0
        ? 0.0
        : (used / limit).clamp(0.0, 1.0);
    final counterText = isUnlimited
        ? '$used / ${l10n.activationUnlimited}'
        : '$used / $limit';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: isExceeded
            ? colorScheme.errorContainer.withValues(alpha: 0.4)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.activationAccountsQuota,
                  style: theme.textTheme.labelLarge,
                ),
              ),
              Text(
                counterText,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: isExceeded
                      ? colorScheme.error
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (!isUnlimited) ...[
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                color: isExceeded ? colorScheme.error : colorScheme.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaidFeaturesCard extends StatelessWidget {
  const _PaidFeaturesCard({required this.snapshot});

  final EntitlementsSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.activationPaidFeatures,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final feature in PaidFeature.values)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _iconFor(feature),
                  color: snapshot.hasFeature(feature)
                      ? colorScheme.primary
                      : colorScheme.outline,
                ),
                title: Text(_labelFor(l10n, feature)),
                trailing: Icon(
                  snapshot.hasFeature(feature)
                      ? Icons.check_circle
                      : Icons.lock_outline,
                  size: 20,
                  color: snapshot.hasFeature(feature)
                      ? colorScheme.primary
                      : colorScheme.outline,
                ),
              ),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(PaidFeature feature) => switch (feature) {
    PaidFeature.unlimitedBookmarks => Icons.bookmarks_outlined,
    PaidFeature.unlimitedCollections => Icons.folder_special_outlined,
    PaidFeature.documentExport => Icons.file_download_outlined,
    PaidFeature.cloudSync => Icons.cloud_sync_outlined,
    PaidFeature.multiAccount => Icons.group_add_outlined,
  };

  static String _labelFor(AppLocalizations l10n, PaidFeature feature) =>
      switch (feature) {
        PaidFeature.unlimitedBookmarks => l10n.activationFeatureUnlimitedBookmarks,
        PaidFeature.unlimitedCollections =>
          l10n.activationFeatureUnlimitedCollections,
        PaidFeature.documentExport => l10n.activationFeatureDocumentExport,
        PaidFeature.cloudSync => l10n.activationFeatureCloudSync,
        PaidFeature.multiAccount => l10n.activationFeatureMultiAccount,
      };
}

class _DeviceAndRedeemCard extends StatelessWidget {
  const _DeviceAndRedeemCard({
    required this.deviceCode,
    required this.controller,
    required this.isRedeeming,
    required this.onPaste,
    required this.onRedeem,
  });

  final String? deviceCode;
  final TextEditingController controller;
  final bool isRedeeming;
  final VoidCallback onPaste;
  final VoidCallback onRedeem;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (deviceCode case final code?) ...[
              Text(
                l10n.activationDeviceCodeTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.activationDeviceCodeSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        code,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.activationDeviceCodeCopied),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: Text(l10n.activationDeviceCodeCopy),
                    ),
                  ],
                ),
              ),
              const Divider(height: AppSpacing.xl),
            ],
            Text(
              l10n.activationRedeemTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: controller,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: l10n.activationRedeemHint,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: l10n.activationPasteButton,
                  icon: const Icon(Icons.content_paste),
                  onPressed: onPaste,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: isRedeeming ? null : onRedeem,
              child: isRedeeming
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.activationRedeemButton),
            ),
          ],
        ),
      ),
    );
  }
}
