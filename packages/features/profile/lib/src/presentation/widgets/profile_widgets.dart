import 'package:app_ui/app_ui.dart';
// fst:auth:start
// Deliberate cross-feature capability import: profile surfaces auth's
// delete-account flow (see the capability exception in CLAUDE.md).
import 'package:feature_auth/feature_auth.dart';
// fst:auth:end
import 'package:flutter/material.dart';
// fst:auth:start
// Only `profile_header.dart` (an auth-only part) uses Clipboard.
import 'package:flutter/services.dart';
// fst:auth:end
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:storage/storage.dart';
import 'package:theme/theme.dart';

import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';
// fst:auth:start
part 'profile_header.dart';
part 'profile_account.dart';
// fst:auth:end
part 'profile_security_plan.dart';
part 'profile_appearance.dart';
part 'profile_about.dart';

class ProfileBody extends StatefulWidget {
  const ProfileBody({super.key});

  @override
  State<ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<ProfileBody> {
  /// Extra bottom padding so content clears the floating bottom bar.
  static const double _bottomInset = 96;

  // fst:auth:start
  void _onDeleteAccountState(BuildContext context, DeleteAccountState state) {
    switch (state) {
      case DeleteAccountSuccess():
        AppSnackbar.show(
          context,
          message: context.l10n.profileDeleteAccountSuccess,
          variant: AppSnackbarVariant.success,
        );
        // Clearing the session flips the app to signed-out, so the router
        // redirects to the login screen.
        SessionScope.of(context).clearSession();
      case DeleteAccountFailure():
        AppSnackbar.show(
          context,
          message: context.l10n.profileDeleteAccountError,
          variant: AppSnackbarVariant.error,
        );
      case DeleteAccountInitial() || DeleteAccountSubmitting():
        break;
    }
  }
  // fst:auth:end

  @override
  Widget build(BuildContext context) {
    Widget body = AppScaffold(
      title: context.l10n.profileAppBarTitle,
      subtitle: context.l10n.profileSettingsSubtitle,
      padding: EdgeInsets.zero,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          _bottomInset,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // fst:auth:start
                  const _ProfileHeader().animateSlideDown(),
                  const SizedBox(height: AppSpacing.xl),
                  _TelegramSettingsGroup(
                    title: context.l10n.profileSectionAccount,
                    child: const _AccountCard(),
                  ).animateSlideUp(delay: 80.ms),
                  const SizedBox(height: AppSpacing.lg),
                  // fst:auth:end
                  _TelegramSettingsGroup(
                    title: context.l10n.profileSectionGeneral,
                    child: const _SecurityAndPlanCard(),
                  ).animateSlideUp(delay: 110.ms),
                  const SizedBox(height: AppSpacing.lg),
                  _TelegramSettingsGroup(
                    title: context.l10n.profileSectionAppearance,
                    child: const _AppearanceCard(),
                  ).animateSlideUp(delay: 140.ms),
                  const SizedBox(height: AppSpacing.lg),
                  _TelegramSettingsGroup(
                    title: context.l10n.profileSectionAbout,
                    child: const _AboutCard(),
                  ).animateSlideUp(delay: 200.ms),
                  // fst:auth:start
                  const SizedBox(height: AppSpacing.xxl),
                  const _SignOutButton().animateFadeIn(delay: 260.ms),
                  // fst:auth:end
                ],
              ),
            ),
          ),
        ],
      ),
    );
    // fst:auth:start
    body = BlocListener<DeleteAccountCubit, DeleteAccountState>(
      listener: _onDeleteAccountState,
      child: body,
    );
    // fst:auth:end
    return body;
  }
}

/// Telegram-style grouped settings section with a small header label and a
/// rounded card housing one or more [ProfileSettingsTile] rows.
class _TelegramSettingsGroup extends StatelessWidget {
  const _TelegramSettingsGroup({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.md,
            bottom: AppSpacing.xs,
          ),
          child: Text(
            title,
            style: context.textTheme.labelLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Material(
          color: scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
              width: AppBorderWidth.hairline,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ],
    );
  }
}

/// Telegram-style indented hairline separator between rows within a group.
class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 66,
      endIndent: AppSpacing.lg,
      color: context.colorScheme.outlineVariant.withValues(alpha: 0.35),
    );
  }
}

class ProfileSettingsTile extends StatelessWidget {
  const ProfileSettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.isDestructive = false,
    this.badgeColor,
  });

  final FaIconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isDestructive;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final foreground = isDestructive ? scheme.error : scheme.onSurface;
    final effectiveBadgeColor =
        badgeColor ?? (isDestructive ? scheme.error : scheme.primary);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: effectiveBadgeColor,
                borderRadius: BorderRadius.circular(9),
              ),
              child: FaIcon(
                icon,
                size: 15,
                color: context.semanticColors.onMediaBackdrop,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: context.textTheme.bodyLarge?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.semanticColors.mutedForeground,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
