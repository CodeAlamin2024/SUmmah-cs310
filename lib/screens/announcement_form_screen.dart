import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/announcement.dart';
import '../models/announcement_draft.dart';
import '../providers/announcement_provider.dart';
import '../providers/auth_provider.dart';
import '../services/service_exception.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../utils/validators.dart';
import '../widgets/app_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/responsive_scroll_body.dart';

/// S8 – Announcement form (create or edit).
///
/// Validates title, description and category inline. When valid, shows the
/// D2 confirmation dialog, then saves the announcement to Firestore through
/// [AnnouncementProvider], linked to the signed-in admin's user ID. It
/// appears on S1, S3 and S7 straight away. On success the form closes and
/// returns true (S7 shows a SnackBar); on failure it stays open and shows the
/// error. Closing with unsaved edits asks "Discard changes?".
class AnnouncementFormScreen extends StatefulWidget {
  const AnnouncementFormScreen({super.key, this.initialAnnouncement});

  /// When non-null, the form opens pre-filled in edit mode.
  final Announcement? initialAnnouncement;

  @override
  State<AnnouncementFormScreen> createState() => _AnnouncementFormScreenState();
}

class _AnnouncementFormScreenState extends State<AnnouncementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;

  AnnouncementCategory? _selectedCategory;
  DateTime? _selectedDate;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  /// True while the announcement is being saved; disables the buttons.
  bool _saving = false;

  DateTime? _eventAt;
  String? _legacyEventTime;
  bool _showEventError = false;
  bool _draftRestored = false;

  bool get _isEditing => widget.initialAnnouncement != null;

  bool get _isEvent => _selectedCategory == AnnouncementCategory.events;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAnnouncement;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _descriptionController =
        TextEditingController(text: initial?.description ?? '');
    _selectedCategory = initial?.category;
    _selectedDate = initial?.publishedAt;
    _locationController = TextEditingController(text: initial?.location ?? '');
    _eventAt = initial?.eventAt;
    _legacyEventTime = initial?.eventAt == null ? initial?.eventTime : null;
    if (!_isEditing) _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) return;
    final draft = await context.read<AnnouncementProvider>().loadDraft(uid);
    if (!mounted) return;

    if (draft != null && !_hasChanges) {
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
      _locationController.text = draft.location;
      setState(() {
        _selectedCategory = draft.category;
        _selectedDate = draft.publishDate;
        _eventAt = draft.eventAt;
        _draftRestored = true;
      });
    }
    _titleController.addListener(_saveDraft);
    _descriptionController.addListener(_saveDraft);
    _locationController.addListener(_saveDraft);
  }

  void _saveDraft() {
    final uid = context.read<AuthProvider>().user?.uid;
    if (_isEditing || uid == null) return;
    context.read<AnnouncementProvider>().saveDraft(
      uid,
      AnnouncementDraft(
        title: _titleController.text,
        description: _descriptionController.text,
        category: _selectedCategory,
        publishDate: _selectedDate,
        eventAt: _eventAt,
        location: _locationController.text,
      ),
    );
  }

  void _clearDraft() {
    final uid = context.read<AuthProvider>().user?.uid;
    if (_isEditing || uid == null) return;
    context.read<AnnouncementProvider>().saveDraft(
      uid,
      const AnnouncementDraft(),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  bool get _hasChanges {
    final initial = widget.initialAnnouncement;
    if (initial == null) {
      return _titleController.text.trim().isNotEmpty ||
          _descriptionController.text.trim().isNotEmpty ||
          _selectedCategory != null ||
          _selectedDate != null ||
          _eventAt != null ||
          _locationController.text.trim().isNotEmpty;
    }
    final dateChanged = _selectedDate != null &&
        !DateFormatter.isSameDay(_selectedDate!, initial.publishedAt);
    return _titleController.text.trim() != initial.title ||
        _descriptionController.text.trim() != initial.description ||
        _selectedCategory != initial.category ||
        dateChanged ||
        _eventAt != initial.eventAt ||
        _locationController.text.trim() != (initial.location ?? '');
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
      message: 'Your unsaved edits will be lost.',
      actions: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
          ),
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
    _clearDraft();
    Navigator.of(context).pop();
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final initial = _selectedDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2025, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (!mounted || picked == null) return;
    setState(() => _selectedDate = picked);
    _saveDraft();
  }

  static String _formatEvent(DateTime eventAt) =>
      '${DateFormatter.shortWithWeekday(eventAt)}, ${DateFormatter.time(eventAt)}';

  String? get _eventTimeError {
    if (!_isEvent) return null;
    final eventAt = _eventAt;
    if (eventAt == null) {
      return _legacyEventTime == null ? 'Choose the event date and time' : null;
    }
    final unchanged = eventAt == widget.initialAnnouncement?.eventAt;
    if (!unchanged && eventAt.isBefore(DateTime.now())) {
      return 'Choose a time in the future';
    }
    return null;
  }

  Future<void> _pickEventTime() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _eventAt;
    final initialDate = current ?? today.add(const Duration(days: 1));
    final firstDate = current != null && current.isBefore(today)
        ? DateTime(current.year, current.month, current.day)
        : today;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: DateTime(2030, 12, 31),
    );
    if (!mounted || date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: current == null
          ? const TimeOfDay(hour: 19, minute: 0)
          : TimeOfDay.fromDateTime(current),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (!mounted || time == null) return;

    setState(() {
      _eventAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _legacyEventTime = null;
    });
    _saveDraft();
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState!.validate();
    if (!isValid || _eventTimeError != null) {
      setState(() {
        _showEventError = true;
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    // D2 – Publish or save confirmation dialog.
    final confirmed = await AppDialog.show<bool>(
      context,
      title: _isEditing ? 'Save announcement?' : 'Publish announcement?',
      message: _isEditing
          ? '"$title" will be updated in the announcements feed straight away.'
          : '"$title" will appear in the announcements feed straight away.',
      actions: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
          ),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            textStyle: AppTextStyles.link,
          ),
          child: Text(_isEditing ? 'Save' : 'Publish'),
        ),
      ],
    );

    if (!mounted || confirmed != true) return;

    // No date picked: publish now, so it appears at the top of the feed.
    final publishDate = _selectedDate ?? DateTime.now();
    final author = context.read<AuthProvider>().user;
    final provider = context.read<AnnouncementProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final eventAt = _isEvent ? _eventAt : null;
    final eventTime = !_isEvent
        ? null
        : (eventAt != null ? _formatEvent(eventAt) : _legacyEventTime);
    final location = _isEvent ? _locationController.text.trim() : null;

    setState(() => _saving = true);
    try {
      final initial = widget.initialAnnouncement;
      if (initial != null) {
        await provider.update(
          initial
              .copyWith(
                title: title,
                description: description,
                category: _selectedCategory,
                publishedAt: publishDate,
              )
              .withEventDetails(
                eventTime: eventTime,
                location: location,
                eventAt: eventAt,
              ),
        );
      } else {
        await provider.create(
          Announcement(
            id: '',
            title: title,
            description: description,
            category: _selectedCategory!,
            publishedAt: publishDate,
            eventTime: eventTime,
            location: location,
            eventAt: eventAt,
            authorId: author?.uid,
            authorName: author?.displayName,
          ),
        );
      }
      if (!mounted) return;
      _clearDraft();
      navigator.pop(true);
    } on WriteQueuedException catch (error) {
      if (!mounted) return;
      _clearDraft();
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
    final dateText = _selectedDate == null
        ? 'Today'
        : DateFormatter.medium(_selectedDate!);
    final eventAt = _eventAt;
    final eventLabel = eventAt != null
        ? _formatEvent(eventAt)
        : (_legacyEventTime ?? 'Choose date and time');
    final eventError = _showEventError ? _eventTimeError : null;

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
          title: Text(_isEditing ? 'Edit announcement' : 'New announcement'),
        ),
        body: ResponsiveScrollBody(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidateMode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_draftRestored) ...[
                  const Text(
                    'Your unfinished announcement was restored.',
                    style: AppTextStyles.caption,
                  ),
                  const Gap(AppSpacing.lg),
                ],
                const Text('Title', style: AppTextStyles.label),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTextStyles.body,
                  validator: Validators.announcementTitle,
                  decoration: const InputDecoration(
                    hintText: "For example, Jumu'ah time change",
                  ),
                ),
                const Gap(AppSpacing.lg),
                const Text('Description', style: AppTextStyles.label),
                const Gap(AppSpacing.xs + 2),
                TextFormField(
                  controller: _descriptionController,
                  minLines: 4,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTextStyles.body,
                  validator: Validators.announcementDescription,
                  decoration: const InputDecoration(
                    hintText: 'Write the announcement details',
                    alignLabelWithHint: true,
                  ),
                ),
                const Gap(AppSpacing.lg),
                const Text('Category', style: AppTextStyles.label),
                const Gap(AppSpacing.xs + 2),
                DropdownButtonFormField<AnnouncementCategory>(
                  key: ValueKey(_draftRestored),
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  style: AppTextStyles.body,
                  dropdownColor: AppColors.surface,
                  hint: const Text(
                    'Choose a category',
                    style: AppTextStyles.bodySecondary,
                  ),
                  items: [
                    for (final category in AnnouncementCategory.values)
                      DropdownMenuItem<AnnouncementCategory>(
                        value: category,
                        child: Text(category.label),
                      ),
                  ],
                  validator: (value) =>
                      Validators.announcementCategory(value?.label),
                  onChanged: (value) {
                    setState(() => _selectedCategory = value);
                    _saveDraft();
                  },
                ),
                if (_isEvent) ...[
                  const Gap(AppSpacing.lg),
                  const Text('Event date and time', style: AppTextStyles.label),
                  const Gap(AppSpacing.xs + 2),
                  InkWell(
                    onTap: _pickEventTime,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        suffixIcon: const Icon(Icons.event_outlined, size: 20),
                        errorText: eventError,
                        errorMaxLines: 2,
                      ),
                      child: Text(
                        eventLabel,
                        style: eventAt == null && _legacyEventTime == null
                            ? AppTextStyles.bodySecondary
                            : AppTextStyles.body,
                      ),
                    ),
                  ),
                  const Gap(AppSpacing.lg),
                  const Text('Event location', style: AppTextStyles.label),
                  const Gap(AppSpacing.xs + 2),
                  TextFormField(
                    controller: _locationController,
                    textCapitalization: TextCapitalization.sentences,
                    style: AppTextStyles.body,
                    validator: Validators.eventLocation,
                    decoration: const InputDecoration(
                      hintText: 'For example, Masjid study room',
                    ),
                  ),
                ],
                const Gap(AppSpacing.lg),
                const Text(
                  'Publication date (optional)',
                  style: AppTextStyles.label,
                ),
                const Gap(AppSpacing.xs + 2),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      suffixIcon: Icon(Icons.calendar_month_outlined, size: 20),
                    ),
                    child: Text(
                      dateText,
                      style: _selectedDate == null
                          ? AppTextStyles.bodySecondary
                          : AppTextStyles.body,
                    ),
                  ),
                ),
                const Gap(AppSpacing.xs + 2),
                const Text(
                  'Leave empty to publish today',
                  style: AppTextStyles.caption,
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
                        label: _saving
                            ? (_isEditing ? 'Saving…' : 'Publishing…')
                            : (_isEditing ? 'Save changes' : 'Publish'),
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