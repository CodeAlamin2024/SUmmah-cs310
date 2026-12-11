import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/service_exception.dart';
import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/validators.dart';
import '../widgets/app_dialog.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/data_state.dart';
import '../widgets/primary_button.dart';
import '../widgets/responsive_scroll_body.dart';

/// S5 – Admin sign in.
///
/// Signs in with Firebase Authentication (email and password) through
/// [AuthProvider]. Failures such as a wrong password are shown above the
/// button in plain words; a successful sign-in opens the dashboard (S7).
class AdminSignInScreen extends StatefulWidget {
  const AdminSignInScreen({super.key});

  @override
  State<AdminSignInScreen> createState() => _AdminSignInScreenState();
}

class _AdminSignInScreenState extends State<AdminSignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  /// Errors appear only after the first "Sign in" tap, then update live.
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  /// True while waiting for Firebase; disables the button.
  bool _submitting = false;

  /// The reason the last sign-in failed, e.g. "Incorrect email or password."
  String? _error;

  bool _sendingReset = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState!.validate();
    if (!isValid) {
      setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await context.read<AuthProvider>().signIn(
            email: _emailController.text,
            password: _passwordController.text,
          );
      // Replace S5, so Back from the dashboard returns to Home.
      navigator.pushReplacementNamed(AppRoutes.adminDashboard);
    } on ServiceException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _forgotPassword() async {
    if (_sendingReset) return;
    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    if (Validators.email(email) != null) {
      setState(
        () => _error = 'Enter your email address above, then tap '
            '"Forgot password?" again.',
      );
      return;
    }

    final confirmed = await AppDialog.show<bool>(
      context,
      title: 'Reset your password?',
      message: 'We will email a link to $email so you can choose a new '
          'password.',
      actions: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            textStyle: AppTextStyles.link,
          ),
          child: const Text('Send link'),
        ),
      ],
    );
    if (!mounted || confirmed != true) return;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sendingReset = true;
      _error = null;
    });
    try {
      await auth.sendPasswordReset(email);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'If an account exists for $email, a reset link is on its way.',
          ),
        ),
      );
    } on ServiceException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sendingReset = false);
    }
  }

  void _openCreateAccount() {
    Navigator.of(context).pushNamed(AppRoutes.createAccount);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ResponsiveScrollBody(
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidateMode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthHeader(
                  title: 'Admin sign in',
                  subtitle: 'For masjid organisers',
                ),
                const Gap(AppSpacing.xl),
                if (_error != null) ...[
                  FormErrorBanner(message: _error!),
                  const Gap(AppSpacing.lg),
                ],
                AppTextField(
                  label: 'Email',
                  hint: 'name@sabanciuniv.edu',
                  prefixIcon: Icons.mail_outline,
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: Validators.email,
                ),
                const Gap(AppSpacing.lg),
                AppTextField(
                  label: 'Password',
                  hint: 'Password',
                  prefixIcon: Icons.lock_outline,
                  controller: _passwordController,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  validator: Validators.requiredPassword,
                  onFieldSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _submitting || _sendingReset
                        ? null
                        : _forgotPassword,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      textStyle: AppTextStyles.link,
                    ),
                    child: Text(
                      _sendingReset ? 'Sending link…' : 'Forgot password?',
                    ),
                  ),
                ),
                const Gap(AppSpacing.md),
                PrimaryButton(
                  label: _submitting ? 'Signing in…' : 'Sign in',
                  onPressed: _submitting ? null : _submit,
                ),
                const Gap(AppSpacing.md),
                AuthFooterLink(
                  prompt: "Don't have an account?",
                  actionLabel: 'Create one',
                  onTap: _openCreateAccount,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
