import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/service_exception.dart';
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

/// S6 – Create account.
///
/// Four-field form with inline validation. A valid submission creates the
/// account with Firebase Authentication and saves the admin's profile in
/// Firestore (`users/{uid}`). Errors such as "email already in use" are
/// shown above the button; on success the D1 dialog confirms it and opens
/// the dashboard, already signed in.
class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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
    try {
      await context.read<AuthProvider>().signUp(
            fullName: _nameController.text,
            email: _emailController.text,
            password: _passwordController.text,
          );
    } on ServiceException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _submitting = false;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _submitting = false);

    // D1 – confirmation dialog after a successful sign-up.
    await AppDialog.show<void>(
      context,
      icon: Icons.check_circle_outline,
      title: 'Account created',
      message: 'Welcome, ${_nameController.text.trim()}. You are signed in and '
          'can now manage the masjid timetable and announcements.',
      actions: (dialogContext) => [
        PrimaryButton(
          label: 'Go to dashboard',
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    );

    if (!mounted) return;
    // Open S7 with Home underneath, so Back never returns to S5 or S6.
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.adminDashboard,
      ModalRoute.withName(AppRoutes.shell),
    );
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
        title: const Text('Create account'),
      ),
      body: ResponsiveScrollBody(
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidateMode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'For masjid volunteers who manage times and announcements.',
                  style: AppTextStyles.bodySecondary,
                ),
                const Gap(AppSpacing.xl),
                if (_error != null) ...[
                  FormErrorBanner(message: _error!),
                  const Gap(AppSpacing.lg),
                ],
                AppTextField(
                  label: 'Full name',
                  hint: 'Your name',
                  prefixIcon: Icons.person_outline,
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  validator: Validators.fullName,
                ),
                const Gap(AppSpacing.lg),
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
                  hint: 'At least ${Validators.minPasswordLength} characters',
                  prefixIcon: Icons.lock_outline,
                  controller: _passwordController,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: Validators.newPassword,
                ),
                const Gap(AppSpacing.lg),
                AppTextField(
                  label: 'Confirm password',
                  hint: 'Repeat your password',
                  prefixIcon: Icons.lock_outline,
                  controller: _confirmController,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  validator: Validators.confirmPassword(
                    () => _passwordController.text,
                  ),
                  onFieldSubmitted: (_) => _submit(),
                ),
                const Gap(AppSpacing.xl),
                PrimaryButton(
                  label: _submitting ? 'Creating account…' : 'Create account',
                  onPressed: _submitting ? null : _submit,
                ),
                const Gap(AppSpacing.md),
                AuthFooterLink(
                  prompt: 'Already have an account?',
                  actionLabel: 'Sign in',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
