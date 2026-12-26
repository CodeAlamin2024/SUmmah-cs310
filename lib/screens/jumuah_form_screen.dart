import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/jumuah_info.dart';
import '../models/model_parsing.dart';
import '../providers/auth_provider.dart';
import '../providers/jumuah_provider.dart';
import '../services/service_exception.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../utils/validators.dart';
import '../widgets/app_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/responsive_scroll_body.dart';

class JumuahFormScreen extends StatefulWidget {
  const JumuahFormScreen({super.key, this.initialInfo});

  final JumuahInfo? initialInfo;

  static const int maxNotices = 6;
  static const TimeOfDay defaultKhutbah = TimeOfDay(hour: 13, minute: 0);
  static const TimeOfDay defaultSalah = TimeOfDay(hour: 13, minute: 20);

  @override
  State<JumuahFormScreen> createState() => _JumuahFormScreenState();
}

class _JumuahFormScreenState extends State<JumuahFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _locationNameController;
  late final TextEditingController _locationNoteController;
  late final TextEditingController _khutbahNoteController;
  late final TextEditingController _khutbahTrController;
  late final TextEditingController _khutbahEnController;
  final List<TextEditingController> _noticeControllers = [];

  late TimeOfDay _khutbahTime;
  late TimeOfDay _salahTime;
  late final String _initialSnapshot;

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  bool _showTimeError = false;
  bool _saving = false;

  bool get _isEditing => widget.initialInfo != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialInfo;
    _khutbahTime =
        _parseTime(initial?.khutbahTime) ?? JumuahFormScreen.defaultKhutbah;
    _salahTime = _parseTime(initial?.salahTime) ?? JumuahFormScreen.defaultSalah;
    _locationNameController =
        TextEditingController(text: initial?.locationName ?? '');
    _locationNoteController =
        TextEditingController(text: initial?.locationNote ?? '');
    _khutbahNoteController =
        TextEditingController(text: initial?.khutbahNote ?? '');
    _khutbahTrController =
        TextEditingController(text: initial?.khutbahUrlTr ?? '');
    _khutbahEnController =
        TextEditingController(text: initial?.khutbahUrlEn ?? '');
    for (final notice in initial?.notices ?? const <String>[]) {
      _noticeControllers.add(TextEditingController(text: notice));
    }
    _initialSnapshot = _snapshot();
  }

  @override
  void dispose() {
    _locationNameController.dispose();
    _locationNoteController.dispose();
    _khutbahNoteController.dispose();
    _khutbahTrController.dispose();
    _khutbahEnController.dispose();
    for (final controller in _noticeControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  static TimeOfDay? _parseTime(String? value) {
    final minutes = ModelParsing.minutesOfDay(value);
    if (minutes == null) return null;
    return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  }

  String? get _timeError {
    if (DateFormatter.toMinutes(_salahTime) <=
        DateFormatter.toMinutes(_khutbahTime)) {
      return 'Salah must be after the khutbah '
          '(${DateFormatter.time24(_khutbahTime)})';
    }
    return null;
  }

  List<String> get _notices => [
    for (final controller in _noticeControllers)
      if (controller.text.trim().isNotEmpty) controller.text.trim(),
  ];

  String _snapshot() => [
    DateFormatter.time24(_khutbahTime),
    DateFormatter.time24(_salahTime),
    _locationNameController.text.trim(),
    _locationNoteController.text.trim(),
    _khutbahNoteController.text.trim(),
    _khutbahTrController.text.trim(),
    _khutbahEnController.text.trim(),
    ..._notices,
  ].join('\n');

  bool get _hasChanges => _snapshot() != _initialSnapshot;

  void _addNotice() {
    if (_noticeControllers.length >= JumuahFormScreen.maxNotices) return;
    setState(() => _noticeControllers.add(TextEditingController()));
  }

  void _removeNotice(int index) {
    final controller = _noticeControllers[index];
    setState(() => _noticeControllers.removeAt(index));
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }

  Future<void> _pickTime({required bool isKhutbah}) async {
    FocusScope.of(context).unfocus();
    final picked = await showTimePicker(
      context: context,
      initialTime: isKhutbah ? _khutbahTime : _salahTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (isKhutbah) {
        _khutbahTime = picked;
      } else {
        _salahTime = picked;
      }
    });
  }

  Future<void> _handleClose() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_hasChanges) {
      Navigator.of(context).pop();
      return;
    }

    final discard = await AppDialog.show<bool>(
      context,
      title: 'Discard changes?',
      message: "Your unsaved Jumu'ah edits will be lost.",
      actions: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
          child: const Text('Keep editing'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.error,
            textStyle: AppTextStyles.link,
          ),
          child: const Text('Discard'),
        ),
      ],
    );

    if (!mounted || discard != true) return;
    Navigator.of(context).pop();
  }

  static String? _optional(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    final fieldsValid = _formKey.currentState!.validate();
    if (!fieldsValid || _timeError != null) {
      setState(() {
        _showTimeError = true;
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final confirmed = await AppDialog.show<bool>(
      context,
      title: "Save Jumu'ah details?",
      message: "Home and the Jumu'ah tab will show the new details "
          'straight away.',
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
          child: const Text('Save'),
        ),
      ],
    );

    if (!mounted || confirmed != true) return;

    final admin = context.read<AuthProvider>().user;
    final provider = context.read<JumuahProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final info = JumuahInfo(
      khutbahTime: DateFormatter.time24(_khutbahTime),
      salahTime: DateFormatter.time24(_salahTime),
      locationName: _locationNameController.text.trim(),
      locationNote: _locationNoteController.text.trim(),
      khutbahNote: _khutbahNoteController.text.trim(),
      notices: _notices,
      khutbahUrlTr: _optional(_khutbahTrController),
      khutbahUrlEn: _optional(_khutbahEnController),
      updatedBy: admin?.uid,
    );

    setState(() => _saving = true);
    try {
      await provider.save(info);
      if (!mounted) return;
      navigator.pop(true);
    } on WriteQueuedException catch (error) {
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } on ServiceException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeError = _showTimeError ? _timeError : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleClose();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: _handleClose,
          ),
          title: Text(_isEditing ? "Edit Jumu'ah" : "Publish Jumu'ah"),
        ),
        body: ResponsiveScrollBody(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidateMode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _TimeField(
                        label: 'Khutbah',
                        time: _khutbahTime,
                        onTap: () => _pickTime(isKhutbah: true),
                      ),
                    ),
                    const Gap(AppSpacing.md),
                    Expanded(
                      child: _TimeField(
                        label: 'Salah',
                        time: _salahTime,
                        errorText: timeError,
                        onTap: () => _pickTime(isKhutbah: false),
                      ),
                    ),
                  ],
                ),
                const Gap(AppSpacing.lg),
                const Text('Location', style: AppTextStyles.label),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _locationNameController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  style: AppTextStyles.body,
                  validator: Validators.jumuahLocationName,
                  decoration: const InputDecoration(
                    hintText: 'For example, Sabancı University Masjid',
                  ),
                ),
                const Gap(AppSpacing.lg),
                const Text('Location note', style: AppTextStyles.label),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _locationNoteController,
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTextStyles.body,
                  validator: Validators.jumuahNote,
                  decoration: const InputDecoration(
                    hintText: 'Entrance, overflow area, parking',
                  ),
                ),
                const Gap(AppSpacing.lg),
                const Text('Khutbah note', style: AppTextStyles.label),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _khutbahNoteController,
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTextStyles.body,
                  validator: Validators.jumuahNote,
                  decoration: const InputDecoration(
                    hintText: 'Language, topic or speaker',
                  ),
                ),
                const Gap(AppSpacing.lg),
                const Text(
                  'Turkish khutbah link (optional)',
                  style: AppTextStyles.label,
                ),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _khutbahTrController,
                  keyboardType: TextInputType.url,
                  style: AppTextStyles.body,
                  validator: Validators.optionalLink,
                  decoration: const InputDecoration(
                    hintText: 'https://dinhizmetleri.diyanet.gov.tr/…',
                  ),
                ),
                const Gap(AppSpacing.lg),
                const Text(
                  'English khutbah link (optional)',
                  style: AppTextStyles.label,
                ),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _khutbahEnController,
                  keyboardType: TextInputType.url,
                  style: AppTextStyles.body,
                  validator: Validators.optionalLink,
                  decoration: const InputDecoration(
                    hintText: 'Link to the English translation',
                  ),
                ),
                const Gap(AppSpacing.xl),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Congregation notices',
                        style: AppTextStyles.label,
                      ),
                    ),
                    TextButton.icon(
                      onPressed:
                          _noticeControllers.length >= JumuahFormScreen.maxNotices
                          ? null
                          : _addNotice,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add notice'),
                    ),
                  ],
                ),
                if (_noticeControllers.isEmpty)
                  const Text(
                    'No notices. They are optional.',
                    style: AppTextStyles.caption,
                  ),
                for (var i = 0; i < _noticeControllers.length; i++)
                  Padding(
                    key: ObjectKey(_noticeControllers[i]),
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _noticeControllers[i],
                            textCapitalization: TextCapitalization.sentences,
                            style: AppTextStyles.body,
                            validator: Validators.jumuahNotice,
                            decoration: InputDecoration(
                              hintText: 'Notice ${i + 1}',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove notice ${i + 1}',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.primary,
                          ),
                          onPressed: () => _removeNotice(i),
                        ),
                      ],
                    ),
                  ),
                const Gap(AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Cancel',
                        onPressed: _saving ? null : _handleClose,
                      ),
                    ),
                    const Gap(AppSpacing.md),
                    Expanded(
                      child: PrimaryButton(
                        label: _saving ? 'Saving…' : 'Save details',
                        onPressed: _saving ? null : _submit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.time,
    required this.onTap,
    this.errorText,
  });

  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.label),
        const Gap(AppSpacing.xs + 2),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InputDecorator(
            decoration: InputDecoration(
              suffixIcon: const Icon(Icons.schedule, size: 20),
              errorText: errorText,
              errorMaxLines: 3,
            ),
            child: Text(DateFormatter.time24(time), style: AppTextStyles.body),
          ),
        ),
      ],
    );
  }
}
