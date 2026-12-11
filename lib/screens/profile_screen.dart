import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../providers/load_status.dart';
import '../providers/profile_provider.dart';
import '../services/service_exception.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../utils/validators.dart';
import '../widgets/app_text_field.dart';
import '../widgets/data_state.dart';
import '../widgets/info_row.dart';
import '../widgets/primary_button.dart';
import '../widgets/responsive_scroll_body.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AuthProvider>().user;
    final provider = context.watch<ProfileProvider>();

    Widget body;
    if (account == null || provider.status == LoadStatus.loading) {
      body = const LoadingPanel(message: 'Loading your profile…');
    } else if (provider.status == LoadStatus.error) {
      body = ErrorPanel(
        title: 'Could not load your profile',
        message: provider.errorMessage ?? '',
        onRetry: provider.retry,
      );
    } else {
      body = _ProfileForm(
        key: ValueKey(account.uid),
        account: account,
        profile: provider.profile,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Your profile')),
      body: ResponsiveScrollBody(child: body),
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({super.key, required this.account, this.profile});

  final AppUser account;
  final AppUser? profile;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.profile?.fullName ?? widget.account.fullName ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
      return;
    }

    final provider = context.read<ProfileProvider>();
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _saving = true);
    try {
      await provider.updateFullName(widget.account, _nameController.text);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
    } on ServiceException catch (error) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final email = profile == null || profile.email.isEmpty
        ? widget.account.email
        : profile.email;
    final createdAt = profile?.createdAt;

    return Form(
      key: _formKey,
      autovalidateMode: _autovalidateMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profile == null) ...[
            const FormErrorBanner(
              message: 'No profile is saved for this account yet. '
                  'Save your name to create one.',
            ),
            const Gap(AppSpacing.lg),
          ],
          AppTextField(
            label: 'Full name',
            controller: _nameController,
            prefixIcon: Icons.person_outline,
            validator: Validators.fullName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _save(),
          ),
          const Gap(AppSpacing.lg),
          InfoRow(
            icon: Icons.mail_outline,
            title: 'Email',
            description: email,
          ),
          if (createdAt != null) ...[
            const Gap(AppSpacing.md),
            InfoRow(
              icon: Icons.event_outlined,
              title: 'Admin since',
              description: DateFormatter.medium(createdAt),
            ),
          ],
          const Gap(AppSpacing.xl),
          PrimaryButton(
            label: _saving ? 'Saving…' : 'Save profile',
            onPressed: _saving ? null : _save,
          ),
          const Gap(AppSpacing.md),
          const Text(
            'Your profile is stored under your user ID and only you can '
            'read or change it.',
            style: AppTextStyles.caption,
            textAlign: TextAlign.center,
          ),
          const Gap(AppSpacing.xs),
          Text(
            'User ID: ${widget.account.uid}',
            style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
