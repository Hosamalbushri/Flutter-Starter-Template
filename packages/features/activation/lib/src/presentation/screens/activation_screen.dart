import 'package:app_ui/app_ui.dart';
import 'package:architecture/architecture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';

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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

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
          final planLabel = switch (snapshot.plan) {
            SubscriptionPlan.free => l10n.activationPlanFree,
            SubscriptionPlan.pro => l10n.activationPlanPro,
            SubscriptionPlan.enterprise => l10n.activationPlanEnterprise,
          };

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.activationCurrentPlan,
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Icon(
                            snapshot.plan == SubscriptionPlan.free
                                ? Icons.workspace_premium_outlined
                                : Icons.workspace_premium,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            planLabel,
                            style: theme.textTheme.headlineSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        snapshot.expiresAt != null
                            ? l10n.activationExpiresOn(
                                snapshot.expiresAt!
                                    .toLocal()
                                    .toIso8601String()
                                    .split('T')
                                    .first,
                              )
                            : l10n.activationLifetime,
                        style: theme.textTheme.bodySmall,
                      ),
                      if (snapshot.isOfflineGraceActive) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Chip(label: Text(l10n.activationOfflineGrace)),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.activationUsageLimits,
                style: theme.textTheme.titleMedium,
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
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.activationPaidFeatures,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final feature in PaidFeature.values)
                ListTile(
                  dense: true,
                  leading: Icon(
                    snapshot.hasFeature(feature)
                        ? Icons.check_circle
                        : Icons.lock_outline,
                    color: snapshot.hasFeature(feature)
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                  ),
                  title: Text(feature.id),
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.activationRedeemTitle,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _keyController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        hintText: l10n.activationRedeemHint,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: state.isRedeeming
                        ? null
                        : () => context.read<ActivationCubit>().redeemKey(
                            userId: widget.userId,
                            licenseKey: _keyController.text,
                          ),
                    child: state.isRedeeming
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.activationRedeemButton),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
