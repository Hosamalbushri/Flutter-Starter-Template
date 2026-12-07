import 'package:app_ui/app_ui.dart';
import 'package:architecture/architecture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../auth_routes.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.isAddAccount = false});

  final bool isAddAccount;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  AuthBloc? _authBloc;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<AuthBloc>();
    _authBloc = bloc;
    if (bloc.state is AuthFailure) {
      bloc.add(const AuthErrorCleared());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _authBloc = context.read<AuthBloc>();
  }

  @override
  void dispose() {
    final bloc = _authBloc;
    if (bloc != null && bloc.state is AuthFailure) {
      bloc.add(const AuthErrorCleared());
    }
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final authBloc = context.read<AuthBloc>();
    if (authBloc.state is AuthSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    authBloc.add(
      AuthSignInRequested(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  void _showPasswordRecoveryUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.loginPasswordRecoveryUnavailable)),
    );
  }

  void _showSocialUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.loginSocialUnavailable)),
    );
  }

  String _localizeFailure(Failure failure) => switch (failure) {
    InvalidCredentialsFailure() => context.l10n.errorInvalidCredentials,
    FeatureLockedFailure() => context.l10n.activationMultiAccountLimit(
      EntitlementsGuard.freeMaxAccounts,
    ),
    _ => context.l10n.errorUnknown,
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final screen = Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: widget.isAddAccount
          ? AppTopBar(
              title: context.l10n.appTitle,
              leading: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => context.pop(),
                icon: FaIcon(
                  isRtl
                      ? FontAwesomeIcons.chevronRight
                      : FontAwesomeIcons.chevronLeft,
                  size: AppIconSize.sm,
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 420;
            final verticalPadding = isCompact ? AppSpacing.xl : AppSpacing.xxxl;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - (verticalPadding * 2),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: BlocBuilder<AuthBloc, AuthState>(
                      builder: (context, state) {
                        final isSubmitting = state is AuthSubmitting;
                        final errorMessage = state is AuthFailure
                            ? _localizeFailure(state.failure)
                            : null;

                        return Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _BrandHeader().animateSlideDown(),
                              const SizedBox(height: AppSpacing.lg),
                              _LoginHeading(
                                isCompact: isCompact,
                              ).animateSlideDown(delay: 50.ms),
                              const SizedBox(height: AppSpacing.xxl),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? colorScheme.surfaceContainerLow
                                      : colorScheme.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.lg,
                                  ),
                                  border: Border.all(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: isDark ? 0.36 : 0.6),
                                    width: AppBorderWidth.hairline,
                                  ),
                                  boxShadow: [
                                    if (!isDark)
                                      BoxShadow(
                                        color: colorScheme.shadow.withValues(
                                          alpha: 0.04,
                                        ),
                                        blurRadius: 16,
                                        offset: const Offset(0, 4),
                                      ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _LoginTextField(
                                      controller: _usernameController,
                                      label: context.l10n.loginUsernameLabel,
                                      hint: context.l10n.loginUsernameHint,
                                      icon: FontAwesomeIcons.envelope,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [
                                        AutofillHints.username,
                                        AutofillHints.email,
                                      ],
                                      validator: (value) =>
                                          (value == null ||
                                              value.trim().isEmpty)
                                          ? context.l10n.fieldRequired
                                          : null,
                                    ).animateSlideLeft(delay: 100.ms),
                                    const SizedBox(height: AppSpacing.lg),
                                    _LoginTextField(
                                      controller: _passwordController,
                                      label: context.l10n.loginPasswordLabel,
                                      hint: context.l10n.loginPasswordHint,
                                      icon: FontAwesomeIcons.lock,
                                      obscureText: _obscurePassword,
                                      autofillHints: const [
                                        AutofillHints.password,
                                      ],
                                      suffix: IconButton(
                                        tooltip: _obscurePassword
                                            ? context.l10n.loginShowPassword
                                            : context.l10n.loginHidePassword,
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                        icon: FaIcon(
                                          _obscurePassword
                                              ? FontAwesomeIcons.eyeSlash
                                              : FontAwesomeIcons.eye,
                                          size: 16,
                                        ),
                                      ),
                                      onSubmitted: (_) => _submit(),
                                      validator: (value) =>
                                          (value == null || value.isEmpty)
                                          ? context.l10n.fieldRequired
                                          : null,
                                      trailingLabel: TextButton(
                                        onPressed: isSubmitting
                                            ? null
                                            : _showPasswordRecoveryUnavailable,
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          textStyle: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        child: Text(
                                          context.l10n.loginForgotPassword,
                                        ),
                                      ),
                                    ).animateSlideLeft(delay: 160.ms),
                                    if (errorMessage != null) ...[
                                      const SizedBox(height: AppSpacing.md),
                                      Text(
                                        errorMessage,
                                        style: TextStyle(
                                          color: colorScheme.error,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        textAlign: TextAlign.center,
                                      ).animateShake(),
                                    ],
                                    const SizedBox(height: AppSpacing.xl),
                                    AppButton(
                                      label: context.l10n.loginSubmit,
                                      icon: isRtl
                                          ? FontAwesomeIcons.arrowLeft
                                          : FontAwesomeIcons.arrowRight,
                                      onPressed: _submit,
                                      isLoading: isSubmitting,
                                      expand: true,
                                    ).animateSlideUp(delay: 220.ms),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xl),
                              _LoginDivider(
                                label: context.l10n.loginDividerLabel,
                              ).animateSlideUp(delay: 260.ms),
                              const SizedBox(height: AppSpacing.lg),
                              Row(
                                children: [
                                  Expanded(
                                    child: _SocialButton(
                                      label: context.l10n.loginGoogle,
                                      icon: FontAwesomeIcons.google,
                                      onPressed: isSubmitting
                                          ? null
                                          : _showSocialUnavailable,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: _SocialButton(
                                      label: context.l10n.loginApple,
                                      icon: FontAwesomeIcons.apple,
                                      onPressed: isSubmitting
                                          ? null
                                          : _showSocialUnavailable,
                                    ),
                                  ),
                                ],
                              ).animateSlideUp(delay: 300.ms),
                              const SizedBox(height: AppSpacing.xxl),
                              _RegisterPrompt(
                                isSubmitting: isSubmitting,
                                isAddAccount: widget.isAddAccount,
                              ).animateSlideUp(delay: 340.ms),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (!widget.isAddAccount) return screen;
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (prev, curr) =>
          prev is AuthSubmitting && curr is AuthAuthenticated,
      listener: (context, _) {
        context.go('/');
      },
      child: screen,
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary.withValues(alpha: isDark ? 0.18 : 0.10),
            border: Border.all(
              color: colorScheme.primary.withValues(alpha: 0.24),
              width: AppBorderWidth.hairline,
            ),
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/icons/logo.png',
              package: 'app_ui',
              width: 60,
              height: 60,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          context.l10n.appTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: context.textTheme.labelLarge?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _LoginHeading extends StatelessWidget {
  const _LoginHeading({required this.isCompact});

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          context.l10n.loginHeadline,
          textAlign: TextAlign.center,
          style: context.textTheme.headlineMedium?.copyWith(
            color: context.colorScheme.onSurface,
            fontSize: isCompact ? 26 : 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          context.l10n.loginSubtitle,
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.semanticColors.mutedForeground,
          ),
        ),
      ],
    );
  }
}

class _LoginTextField extends StatelessWidget {
  const _LoginTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.trailingLabel,
    this.suffix,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final FaIconData icon;
  final Widget? trailingLabel;
  final Widget? suffix;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;
    final iconColor = colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: context.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ?trailingLabel,
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          validator: validator,
          onFieldSubmitted: onSubmitted,
          style: context.textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: context.textTheme.bodyMedium?.copyWith(
              color: colorScheme.outline,
            ),
            prefixIcon: Center(
              widthFactor: 1,
              child: FaIcon(icon, color: iconColor, size: 16),
            ),
            suffixIcon: suffix,
            filled: true,
            fillColor: isDark
                ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.45)
                : colorScheme.surfaceContainerLow,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            constraints: const BoxConstraints(minHeight: 48),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: colorScheme.error),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: colorScheme.error, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginDivider extends StatelessWidget {
  const _LoginDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Divider(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              color: context.semanticColors.mutedForeground,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final FaIconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          backgroundColor: isDark
              ? colorScheme.surfaceContainerLow
              : colorScheme.surfaceContainerLowest,
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        icon: FaIcon(icon, size: 18),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _RegisterPrompt extends StatelessWidget {
  const _RegisterPrompt({
    required this.isSubmitting,
    this.isAddAccount = false,
  });

  final bool isSubmitting;
  final bool isAddAccount;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          context.l10n.loginRegisterPrompt,
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.semanticColors.mutedForeground,
          ),
        ),
        TextButton(
          onPressed: isSubmitting
              ? null
              : () => context.push(
                  isAddAccount
                      ? AuthRoutes.addAccountRegister
                      : AuthRoutes.register,
                ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(context.l10n.loginNavigateToRegister),
        ),
      ],
    );
  }
}
