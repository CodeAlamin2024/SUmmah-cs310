import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/announcement.dart';
import '../models/app_user.dart';
import '../models/jumuah_info.dart';
import '../models/prayer_schedule.dart';
import '../providers/announcement_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/connection_provider.dart';
import '../providers/jumuah_provider.dart';
import '../providers/load_status.dart';
import '../providers/timetable_provider.dart';
import '../services/app_services.dart';
import '../services/prayer_service.dart';
import '../services/service_exception.dart';
import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../widgets/app_dialog.dart';
import '../widgets/data_state.dart';
import '../widgets/offline_banner.dart';
import '../widgets/primary_button.dart';
import '../widgets/responsive_scroll_body.dart';
import 'announcement_form_screen.dart';
import 'jumuah_form_screen.dart';
import 'timetable_form_screen.dart';

enum _AdminSection { announcements, timetable }

/// S7 – Admin dashboard (signed-in admins only, see AdminGate).
///
/// The organiser's home with two switchable sections:
/// * Announcements: the announcements this admin published (each admin sees
///   and manages only their own), with add, edit (S8) and delete (D3).
/// * Timetable: every scheduled day, with add, edit (S9) and delete.
///
/// All data comes from the shared providers (Firestore), so changes appear
/// on Home, the timetable and the announcements feed straight away. Each
/// section handles loading, error and empty states; an empty project can be
/// filled with sample records. "Sign out" ends the session and returns to
/// the sign-in screen (S5).
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  _AdminSection _section = _AdminSection.announcements;

  /// True while sample data is being written.
  bool _seeding = false;

  void _exitToStudentView() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.shell, (_) => false);
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signOut() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AuthProvider>().signOut();
    } on ServiceException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    // Back to S5 with only Home underneath: the dashboard and forms are
    // gone, so Back cannot return to a protected screen.
    navigator.pushNamedAndRemoveUntil(
      AppRoutes.adminSignIn,
      ModalRoute.withName(AppRoutes.shell),
    );
    messenger.showSnackBar(const SnackBar(content: Text('Signed out')));
  }

  Future<void> _addSampleData(AppUser user) async {
    if (context.read<ConnectionProvider>().isOffline) {
      _showMessage('Connect to the internet to add the sample data.');
      return;
    }
    final confirmed = await AppDialog.show<bool>(
      context,
      title: 'Add sample data?',
      message: "This adds Jumu'ah details, a 17-day timetable and sample "
          'announcements to the database, published under your name.',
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
          child: const Text('Add'),
        ),
      ],
    );
    if (!mounted || confirmed != true) return;

    final seed = context.read<AppServices>().seed;
    final existingTitles = {
      for (final a in context.read<AnnouncementProvider>().allAnnouncements) a.title,
    };
    setState(() => _seeding = true);
    try {
      final result = await seed.addSampleData(
        author: user,
        today: PrayerService.todayInTurkey(),
        existingTitles: existingTitles,
      );
      _showMessage(
        'Added ${result.days} timetable days and '
        '${result.announcements} announcements',
      );
    } on ServiceException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _openAnnouncementForm({Announcement? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: AppRoutes.announcementForm),
        builder: (_) => AnnouncementFormScreen(initialAnnouncement: existing),
      ),
    );

    if (!mounted || saved != true) return;
    _showMessage(
      existing == null ? 'Announcement published' : 'Announcement updated',
    );
  }

  Future<void> _confirmDeleteAnnouncement(Announcement announcement) async {
    // D3 – Delete announcement confirmation dialog.
    final confirmed = await AppDialog.show<bool>(
      context,
      title: 'Delete announcement?',
      message: '"${announcement.title}" will be removed from the '
          "announcements feed. This can't be undone.",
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
            foregroundColor: AppColors.error,
            textStyle: AppTextStyles.link,
          ),
          child: const Text('Delete'),
        ),
      ],
    );

    if (!mounted || confirmed != true) return;

    try {
      await context.read<AnnouncementProvider>().delete(announcement.id);
      _showMessage('Announcement deleted');
    } on ServiceException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _openJumuahForm(JumuahInfo? existing) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: AppRoutes.jumuahForm),
        builder: (_) => JumuahFormScreen(initialInfo: existing),
      ),
    );

    if (!mounted || saved != true) return;
    _showMessage("Jumu'ah details saved");
  }

  DateTime _nextAvailableScheduleDate(List<DaySchedule> days) {
    if (days.isEmpty) return PrayerService.todayInTurkey();
    return days.last.date.add(const Duration(days: 1));
  }

  Future<void> _openTimetableForm({DaySchedule? existing}) async {
    final days = context.read<TimetableProvider>().scheduledDays;
    final existingDates = [
      for (final day in days)
        if (existing == null || !DateFormatter.isSameDay(day.date, existing.date))
          day.date,
    ];

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: AppRoutes.timetableForm),
        builder: (_) => TimetableFormScreen(
          schedule: existing,
          defaultDate: existing == null ? _nextAvailableScheduleDate(days) : null,
          existingDates: existingDates,
        ),
      ),
    );

    if (!mounted || saved != true) return;
    _showMessage(existing == null ? 'Timetable added' : 'Timetable saved');
  }

  Future<void> _confirmDeleteSchedule(DaySchedule schedule) async {
    final dateLabel = DateFormatter.weekdayShort(schedule.date);

    final confirmed = await AppDialog.show<bool>(
      context,
      title: 'Delete timetable?',
      message: 'The timetable for $dateLabel will be removed. '
          "This can't be undone.",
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
            foregroundColor: AppColors.error,
            textStyle: AppTextStyles.link,
          ),
          child: const Text('Delete'),
        ),
      ],
    );

    if (!mounted || confirmed != true) return;

    try {
      await context.read<TimetableProvider>().deleteDay(schedule.date);
      _showMessage('Timetable deleted');
    } on ServiceException catch (error) {
      _showMessage(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final announcements = context.watch<AnnouncementProvider>();
    final timetable = context.watch<TimetableProvider>();
    final isAnnouncements = _section == _AdminSection.announcements;

    // Each admin manages only the announcements they published.
    final mine = user == null ? <Announcement>[] : announcements.byAuthor(user.uid);
    final days = timetable.scheduledDays;

    return Scaffold(
      bottomNavigationBar: const SafeArea(top: false, child: OfflineBanner()),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Admin dashboard'),
        actions: [
          IconButton(
            tooltip: 'Your profile',
            icon: const Icon(Icons.person_outline, color: AppColors.primary),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.profile),
          ),
          TextButton.icon(
            onPressed: _exitToStudentView,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              textStyle: AppTextStyles.link,
            ),
            icon: const Icon(Icons.visibility_outlined, size: 18),
            label: const Text('Student view'),
          ),
          const Gap(AppSpacing.xs),
        ],
      ),
      body: ResponsiveScrollBody(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          96,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Welcome back', style: AppTextStyles.h1),
                      const Gap(AppSpacing.xs),
                      Text(
                        user == null ? 'Signed in' : 'Signed in as ${user.displayName}',
                        style: AppTextStyles.bodySecondary,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Gap(AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _signOut,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    ),
                  ),
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Sign out'),
                ),
              ],
            ),
            const Gap(AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    value: announcements.status == LoadStatus.ready
                        ? '${mine.length}'
                        : '–',
                    label: 'Your announcements',
                  ),
                ),
                const Gap(AppSpacing.md),
                Expanded(
                  child: _SummaryCard(
                    value: timetable.status == LoadStatus.ready ? '${days.length}' : '–',
                    label: 'Days scheduled',
                  ),
                ),
              ],
            ),
            const Gap(AppSpacing.lg),
            _SectionToggle(
              selected: _section,
              onChanged: (next) => setState(() => _section = next),
            ),
            const Gap(AppSpacing.lg),
            if (isAnnouncements)
              _buildAnnouncementsSection(announcements, mine, user)
            else
              _buildTimetableSection(timetable, days, user),
            const Gap(AppSpacing.xl),
            _JumuahAdminSection(onEdit: _openJumuahForm),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isAnnouncements
            ? () => _openAnnouncementForm()
            : () => _openTimetableForm(),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        ),
        icon: const Icon(Icons.add),
        label: Text(
          isAnnouncements ? 'New announcement' : 'Add day',
          style: AppTextStyles.button.copyWith(
            color: AppColors.textOnPrimary,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  /// Empty-state panel with an optional "Add sample data" button.
  Widget _emptyPanel({
    required IconData icon,
    required String message,
    AppUser? user,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.textSecondary),
          const Gap(AppSpacing.sm),
          Text(
            message,
            style: AppTextStyles.bodySecondary,
            textAlign: TextAlign.center,
          ),
          if (user != null) ...[
            const Gap(AppSpacing.lg),
            SecondaryButton(
              label: _seeding ? 'Adding sample data…' : 'Add sample data',
              onPressed: _seeding ? null : () => _addSampleData(user),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnnouncementsSection(
    AnnouncementProvider provider,
    List<Announcement> announcements,
    AppUser? user,
  ) {
    if (provider.status == LoadStatus.loading) {
      return const LoadingPanel(message: 'Loading your announcements…');
    }
    if (provider.status == LoadStatus.error) {
      return ErrorPanel(
        title: 'Could not load announcements',
        message: provider.errorMessage ?? '',
        onRetry: provider.retry,
      );
    }
    if (announcements.isEmpty) {
      return _emptyPanel(
        icon: Icons.campaign_outlined,
        message: 'You have not published any announcements yet. '
            'Tap "New announcement" to publish one.',
        user: user,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final announcement in announcements)
          Padding(
            key: ValueKey(announcement.id),
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _AnnouncementAdminCard(
              announcement: announcement,
              onEdit: () => _openAnnouncementForm(existing: announcement),
              onDelete: () => _confirmDeleteAnnouncement(announcement),
            ),
          ),
      ],
    );
  }

  Widget _buildTimetableSection(
    TimetableProvider provider,
    List<DaySchedule> schedules,
    AppUser? user,
  ) {
    if (provider.status == LoadStatus.loading) {
      return const LoadingPanel(message: 'Loading the timetable…');
    }
    if (provider.status == LoadStatus.error) {
      return ErrorPanel(
        title: 'Could not load the timetable',
        message: provider.errorMessage ?? '',
        onRetry: provider.retry,
      );
    }
    if (schedules.isEmpty) {
      return _emptyPanel(
        icon: Icons.schedule_outlined,
        message: 'No timetable days yet. Tap "Add day" to schedule one.',
        user: user,
      );
    }

    final today = PrayerService.todayInTurkey();
    final rangeLabel = 'Timetable published for '
        '${DateFormatter.range(schedules.first.date, schedules.last.date)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in schedules)
          Padding(
            key: ValueKey(day.date.toIso8601String()),
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _ScheduleAdminCard(
              schedule: day,
              isToday: DateFormatter.isSameDay(day.date, today),
              onEdit: () => _openTimetableForm(existing: day),
              onDelete: () => _confirmDeleteSchedule(day),
            ),
          ),
        const Gap(AppSpacing.md),
        Text(
          rangeLabel,
          style: AppTextStyles.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _JumuahAdminSection extends StatelessWidget {
  const _JumuahAdminSection({required this.onEdit});

  final ValueChanged<JumuahInfo?> onEdit;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JumuahProvider>();
    final info = provider.info;

    if (provider.status == LoadStatus.loading) {
      return const LoadingPanel(message: "Loading Jumu'ah details…");
    }
    if (provider.status == LoadStatus.error) {
      return ErrorPanel(
        title: "Could not load Jumu'ah details",
        message: provider.errorMessage ?? '',
        onRetry: provider.retry,
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
        ),
        child: Row(
          children: [
            const Icon(Icons.mosque_outlined, color: AppColors.primary),
            const Gap(AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("This week's Jumu'ah", style: AppTextStyles.title),
                  const Gap(AppSpacing.xs),
                  Text(
                    info == null
                        ? 'Not published yet'
                        : 'Khutbah ${info.khutbahTime}  ·  '
                              'Salah ${info.salahTime}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => onEdit(info),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: AppTextStyles.link,
              ),
              child: Text(info == null ? 'Publish' : "Edit Jumu'ah"),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppTextStyles.h1),
          const Gap(AppSpacing.xs),
          Text(
            label,
            style: AppTextStyles.caption,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SectionToggle extends StatelessWidget {
  const _SectionToggle({required this.selected, required this.onChanged});

  final _AdminSection selected;
  final ValueChanged<_AdminSection> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ToggleSegment(
              icon: Icons.campaign_outlined,
              label: 'Announcements',
              active: selected == _AdminSection.announcements,
              onTap: () => onChanged(_AdminSection.announcements),
            ),
          ),
          Expanded(
            child: _ToggleSegment(
              icon: Icons.schedule_outlined,
              label: 'Timetable',
              active: selected == _AdminSection.timetable,
              onTap: () => onChanged(_AdminSection.timetable),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.primary : AppColors.textSecondary;

    return Material(
      color: active ? AppColors.primaryTint : Colors.transparent,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm + 2,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: fg),
              const Gap(AppSpacing.xs + 2),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: fg,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnnouncementAdminCard extends StatelessWidget {
  const _AnnouncementAdminCard({
    required this.announcement,
    required this.onEdit,
    required this.onDelete,
  });

  final Announcement announcement;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final meta =
        '${announcement.category.label}  ·  ${DateFormatter.short(announcement.publishedAt)}';

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(announcement.title, style: AppTextStyles.title),
                  const Gap(AppSpacing.xs),
                  Text(meta, style: AppTextStyles.caption),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit announcement',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.edit_outlined,
                size: 20,
                color: AppColors.primary,
              ),
              onPressed: onEdit,
            ),
            IconButton(
              tooltip: 'Delete announcement',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.primary,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleAdminCard extends StatelessWidget {
  const _ScheduleAdminCard({
    required this.schedule,
    required this.isToday,
    required this.onEdit,
    required this.onDelete,
  });

  final DaySchedule schedule;
  final bool isToday;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final iqamahSummary = schedule.prayers
        .map((prayer) => DateFormatter.time(prayer.iqamahTime))
        .join('  ');
    final shortDate = DateFormatter.short(schedule.date);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          DateFormatter.weekdayShort(schedule.date),
                          style: AppTextStyles.title,
                        ),
                        if (isToday)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusPill),
                            ),
                            child: Text(
                              'Today',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textOnPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Gap(AppSpacing.xs),
                    Text(
                      'Iqamah  $iqamahSummary',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit timetable for $shortDate',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Delete timetable for $shortDate',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: AppColors.primary,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}