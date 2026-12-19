import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:shared_contracts/shared_contracts.dart';

import 'entitlements_scope.dart';

/// Conditionally renders [child] when [feature] (or [featureId] for future
/// packages) is unlocked by the active [EntitlementsReader], or renders
/// [lockedBuilder] / a default locked card.
class FeatureGate extends StatelessWidget {
  const FeatureGate({
    super.key,
    this.feature,
    this.featureId,
    required this.child,
    this.lockedBuilder,
    this.onUpgradeTap,
    this.lockedTitle = 'Pro feature',
    this.upgradeLabel = 'Upgrade',
  }) : assert(
         feature != null || featureId != null,
         'Provide either feature or featureId.',
       );

  final PaidFeature? feature;
  final String? featureId;
  final Widget child;
  final WidgetBuilder? lockedBuilder;
  final VoidCallback? onUpgradeTap;
  final String lockedTitle;
  final String upgradeLabel;

  @override
  Widget build(BuildContext context) {
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements == null) return child;

    final resolvedId = feature?.id ?? featureId!;

    return ListenableBuilder(
      listenable: entitlements,
      builder: (context, _) {
        if (entitlements.hasFeatureId(resolvedId)) return child;
        if (lockedBuilder != null) return lockedBuilder!(context);
        return _DefaultLockedCard(
          title: lockedTitle,
          upgradeLabel: upgradeLabel,
          onUpgradeTap: onUpgradeTap,
        );
      },
    );
  }
}

/// Wraps any interactive action (FAB, button, list tile) so it enforces
/// [quotaKey] / [quotaKeyId] and/or [feature] / [featureId] locally before
/// executing [onPressed].
///
/// When restricted, tapping shows an upgrade prompt sheet (via
/// [showEntitlementLimitSheet]) instead of running [onPressed].
class QuotaActionGate extends StatelessWidget {
  const QuotaActionGate({
    super.key,
    required this.onPressed,
    required this.builder,
    this.quotaKey,
    this.quotaKeyId,
    this.feature,
    this.featureId,
    this.onUpgradeTap,
    this.limitReachedTitle = 'Limit reached',
    this.limitReachedMessage =
        'You have reached the usage limit for your current plan.',
    this.upgradeLabel = 'Upgrade',
    this.cancelLabel = 'Cancel',
  });

  final VoidCallback onPressed;
  final Widget Function(BuildContext context, VoidCallback gatedOnPressed)
  builder;
  final QuotaKey? quotaKey;
  final String? quotaKeyId;
  final PaidFeature? feature;
  final String? featureId;
  final VoidCallback? onUpgradeTap;
  final String limitReachedTitle;
  final String limitReachedMessage;
  final String upgradeLabel;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements == null) return builder(context, onPressed);

    final resolvedQuota = quotaKey?.id ?? quotaKeyId;
    final resolvedFeature = feature?.id ?? featureId;

    return ListenableBuilder(
      listenable: entitlements,
      builder: (context, _) {
        final featureAllowed =
            resolvedFeature == null ||
            entitlements.hasFeatureId(resolvedFeature);
        final quotaAllowed =
            resolvedQuota == null || entitlements.canConsumeKey(resolvedQuota);

        void handleTap() {
          if (featureAllowed && quotaAllowed) {
            onPressed();
            return;
          }
          showEntitlementLimitSheet(
            context,
            title: limitReachedTitle,
            message: limitReachedMessage,
            upgradeLabel: upgradeLabel,
            cancelLabel: cancelLabel,
            onUpgradeTap: onUpgradeTap,
          );
        }

        return builder(context, handleTap);
      },
    );
  }
}

/// Displays a modal bottom sheet informing the user about a quota or paid
/// feature limit and offering an upgrade action.
Future<void> showEntitlementLimitSheet(
  BuildContext context, {
  required String title,
  required String message,
  String upgradeLabel = 'Upgrade',
  String cancelLabel = 'Cancel',
  VoidCallback? onUpgradeTap,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.workspace_premium,
                  size: AppIconSize.lg,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(message, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(cancelLabel),
                ),
                if (onUpgradeTap != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onUpgradeTap();
                    },
                    child: Text(upgradeLabel),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _DefaultLockedCard extends StatelessWidget {
  const _DefaultLockedCard({
    required this.title,
    required this.upgradeLabel,
    this.onUpgradeTap,
  });

  final String title;
  final String upgradeLabel;
  final VoidCallback? onUpgradeTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              Icons.lock_outline,
              size: AppIconSize.md,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(title, style: theme.textTheme.titleSmall),
            ),
            if (onUpgradeTap != null)
              FilledButton.tonal(
                onPressed: onUpgradeTap,
                child: Text(upgradeLabel),
              ),
          ],
        ),
      ),
    );
  }
}

/// Displays current consumption against a [QuotaKey] (or [quotaKeyId] for
/// future packages) limit.
class QuotaUsageBanner extends StatelessWidget {
  const QuotaUsageBanner({
    super.key,
    this.quotaKey,
    this.quotaKeyId,
    required this.label,
    this.unlimitedLabel = 'Unlimited',
    this.onUpgradeTap,
    this.upgradeLabel = 'Upgrade',
  }) : assert(
         quotaKey != null || quotaKeyId != null,
         'Provide either quotaKey or quotaKeyId.',
       );

  final QuotaKey? quotaKey;
  final String? quotaKeyId;
  final String label;
  final String unlimitedLabel;
  final VoidCallback? onUpgradeTap;
  final String upgradeLabel;

  @override
  Widget build(BuildContext context) {
    final entitlements = EntitlementsScope.maybeOf(context);
    if (entitlements == null) return const SizedBox.shrink();

    final resolvedKey = quotaKey?.id ?? quotaKeyId!;

    return ListenableBuilder(
      listenable: entitlements,
      builder: (context, _) {
        final status = entitlements.quotaForKey(resolvedKey);
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final isExceeded = status.isExceeded;

        final progress = status.isUnlimited || status.limit == 0
            ? 0.0
            : (status.used / status.limit).clamp(0.0, 1.0);

        final counterText = status.isUnlimited
            ? '${status.used} / $unlimitedLabel'
            : '${status.used} / ${status.limit}';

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
                      label,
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
                  if (isExceeded && onUpgradeTap != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    TextButton(
                      onPressed: onUpgradeTap,
                      child: Text(upgradeLabel),
                    ),
                  ],
                ],
              ),
              if (!status.isUnlimited) ...[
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
      },
    );
  }
}
