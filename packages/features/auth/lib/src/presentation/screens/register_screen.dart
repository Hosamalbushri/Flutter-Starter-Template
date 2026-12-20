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

final _emailPattern = RegExp(r'^[^@]+@[^@]+\.[^@]+$');

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.isAddAccount = false});

  final bool isAddAccount;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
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
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final authBloc = context.read<AuthBloc>();
    if (authBloc.state is AuthSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    authBloc.add(
      AuthRegisterRequested(
        username: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(AuthRoutes.login);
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
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final screen = Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppTopBar(
        title: context.l10n.appTitle,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: _goBack,
          icon: FaIcon(
            isRtl
                ? FontAwesomeIcons.chevronRight
                : FontAwesomeIcons.chevronLeft,
            size: AppIconSize.sm,
          ),
        ),
      ),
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
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _RegisterIntro(
                              isCompact: isCompact,
                            ).animateSlideDown(),
                            const SizedBox(height: AppSpacing.xxl),
                            _RegisterFormCard(
                              formKey: _formKey,
                              emailController: _emailController,
                              passwordController: _passwordController,
                              obscurePassword: _obscurePassword,
                              isSubmitting: isSubmitting,
                              errorMessage: errorMessage,
                              onTogglePassword: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              onSubmit: _submit,
                            ).animateSlideUp(delay: 100.ms),
                            const SizedBox(height: AppSpacing.xxl),
                            _LoginPrompt(
                              isSubmitting: isSubmitting,
                            ).animateSlideUp(delay: 200.ms),
                          ],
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

class _RegisterIntro extends StatelessWidget {
  const _RegisterIntro({required this.isCompact});

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Column(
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
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.l10n.registerHeadline,
          textAlign: TextAlign.center,
          style: context.textTheme.headlineMedium?.copyWith(
            color: colorScheme.onSurface,
            fontSize: isCompact ? 26 : 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          context.l10n.registerSubtitle,
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.semanticColors.mutedForeground,
          ),
        ),
      ],
    );
  }
}

class _RegisterFormCard extends StatelessWidget {
  const _RegisterFormCard({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.isSubmitting,
    required this.onTogglePassword,
    required this.onSubmit,
    this.errorMessage,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool isSubmitting;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(
            alpha: isDark ? 0.36 : 0.6,
          ),
          width: AppBorderWidth.hairline,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RegisterTextField(
              controller: emailController,
              label: context.l10n.registerEmailLabel,
              hint: context.l10n.registerEmailHint,
              icon: FontAwesomeIcons.envelope,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.newUsername,
                AutofillHints.email,
              ],
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) {
                  return context.l10n.fieldRequired;
                }
                if (!_emailPattern.hasMatch(email)) {
                  return context.l10n.registerInvalidEmail;
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            _RegisterTextField(
              controller: passwordController,
              label: context.l10n.registerPasswordLabel,
              hint: context.l10n.registerPasswordHint,
              icon: FontAwesomeIcons.lock,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: (_) => onSubmit(),
              suffix: IconButton(
                tooltip: obscurePassword
                    ? context.l10n.registerShowPassword
                    : context.l10n.registerHidePassword,
                onPressed: onTogglePassword,
                icon: FaIcon(
                  obscurePassword
                      ? FontAwesomeIcons.eyeSlash
                      : FontAwesomeIcons.eye,
                  size: 16,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return context.l10n.fieldRequired;
                }
                if (value.length < 8) {
                  return context.l10n.registerPasswordMinLengthError;
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(
                context.l10n.registerPasswordHelp,
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.semanticColors.mutedForeground,
                ),
              ),
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                errorMessage!,
                style: TextStyle(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ).animateShake(),
            ],
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: context.l10n.registerSubmit,
              onPressed: onSubmit,
              isLoading: isSubmitting,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _RegisterTextField extends StatelessWidget {
  const _RegisterTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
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
          child: Text(
            label,
            style: context.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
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

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt({required this.isSubmitting});

  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          context.l10n.registerLoginPrompt,
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.semanticColors.mutedForeground,
          ),
        ),
        TextButton(
          onPressed: isSubmitting ? null : () => context.go(AuthRoutes.login),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(context.l10n.registerNavigateToLogin),
        ),
      ],
    );
  }
}
