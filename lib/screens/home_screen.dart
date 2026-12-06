import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/jumuah_info.dart';
import '../providers/announcement_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/jumuah_provider.dart';
import '../providers/load_status.dart';
import '../providers/timetable_provider.dart';
import '../services/prayer_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../widgets/announcement_card.dart';
import '../widgets/countdown_timer.dart';
import '../widgets/data_state.dart';
import '../widgets/empty_state.dart';
import '../widgets/prayer_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/responsive_scroll_body.dart';
import '../widgets/section_header.dart';

/// S1 – Home dashboard.
///
/// Answers "when is the next prayer?" without any taps: a live countdown,
/// today's adhan and iqamah times, a Jumu'ah preview and the latest
/// announcements, all read from the shared providers (Firestore data).
/// Each section has its own loading, empty and error state. The admin icon
/// opens S5, or the dashboard directly when an admin is already signed in.
///
/// This widget is a tab body: the bottom navigation bar is provided by the
/// parent shell, so there is no Scaffold here.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    this.onOpenTimetable,
    this.onOpenAnnouncements,
    this.onOpenJumuah,
  });

  /// "Full timetable >" – the shell switches to the Timetable tab.
  final VoidCallback? onOpenTimetable;

  /// "View all >" – the shell switches to the Announcements tab.
  final VoidCallback? onOpenAnnouncements;

  /// "Jumu'ah details" – the shell switches to the Jumu'ah tab.
  final VoidCallback? onOpenJumuah;

  /// How many announcements are previewed on Home.
  static const int previewCount = 2;

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();

    return SafeArea(
      bottom: false,
      child: ClockBuilder(
        builder: (context, now) {
          final today = PrayerService.dateOnly(now);
          final day = timetable.dayFor(today);
          final status = PrayerService.status(timetable.dayFor, now);

          return ResponsiveScrollBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Header(),
                const Gap(AppSpacing.lg),
                Text(DateFormatter.full(today), style: AppTextStyles.label),
                const Gap(AppSpacing.md),
                if (timetable.status == LoadStatus.ready) ...[
                  CountdownTimer(status: status),
                  const Gap(AppSpacing.xl),
                ],
                SectionHeader(
                  title: "Today's prayers",
                  actionLabel: 'Full timetable',
                  onAction: onOpenTimetable,
                ),
                const Gap(AppSpacing.sm),
                switch (timetable.status) {
                  LoadStatus.loading => const LoadingPanel(
                    message: 'Loading prayer times…',
                  ),
                  LoadStatus.error => ErrorPanel(
                    title: 'Could not load prayer times',
                    message: timetable.errorMessage ?? '',
                    onRetry: timetable.retry,
                  ),
                  LoadStatus.ready =>
                    day != null
                        ? PrayerTable(
                            prayers: day.prayers,
                            nextPrayer: PrayerService.highlightedPrayer(
                              status,
                              now,
                            ),
                            now: now,
                          )
                        : const EmptyState(
                            icon: Icons.event_busy_outlined,
                            title: 'No times for today',
                            message:
                                "Today's prayer times have not been published yet.",
                          ),
                },
                const Gap(AppSpacing.xl),
                const SectionHeader(title: "Jumu'ah"),
                const Gap(AppSpacing.sm),
                _JumuahSection(today: today, onOpen: onOpenJumuah),
                const Gap(AppSpacing.xl),
                SectionHeader(
                  title: 'Latest announcements',
                  actionLabel: 'View all',
                  onAction: onOpenAnnouncements,
                ),
                const Gap(AppSpacing.sm),
                const _LatestAnnouncements(),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// App name, masjid name and the admin entry point.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final signedIn = context.select<AuthProvider, bool>(
      (auth) => auth.isSignedIn,
    );

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: const Icon(Icons.mosque, color: AppColors.accent, size: 24),
        ),
        const Gap(AppSpacing.md),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('SUmmah', style: AppTextStyles.h1),
              Text(
                'Sabancı University Masjid',
                style: AppTextStyles.caption,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        // A signed-in admin goes straight to the dashboard; the filled icon
        // shows that the session was kept.
        IconButton.outlined(
          tooltip: signedIn ? 'Admin dashboard' : 'Admin sign in',
          style: IconButton.styleFrom(
            side: const BorderSide(color: AppColors.border),
            backgroundColor: signedIn
                ? AppColors.primaryTint
                : AppColors.surface,
            foregroundColor: AppColors.primary,
          ),
          icon: Icon(
            signedIn
                ? Icons.admin_panel_settings
                : Icons.admin_panel_settings_outlined,
            size: 22,
          ),
          onPressed: () => Navigator.of(context).pushNamed(
            signedIn ? AppRoutes.adminDashboard : AppRoutes.adminSignIn,
          ),
        ),
      ],
    );
  }
}

/// The Jumu'ah preview with its loading, empty and error states.
class _JumuahSection extends StatelessWidget {
  const _JumuahSection({required this.today, this.onOpen});

  final DateTime today;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final jumuah = context.watch<JumuahProvider>();
    final info = jumuah.info;
    switch (jumuah.status) {
      case LoadStatus.loading:
        return const LoadingPanel(message: "Loading Jumu'ah details…");
      case LoadStatus.error:
        return ErrorPanel(
          title: "Could not load Jumu'ah details",
          message: jumuah.errorMessage ?? '',
          onRetry: jumuah.retry,
        );
      case LoadStatus.ready:
        if (info == null) {
          return const EmptyState(
            icon: Icons.mosque_outlined,
            title: "No Jumu'ah details yet",
            message:
                "This week's khutbah and salah times have not been published.",
          );
        }
        return _JumuahPreview(info: info, today: today, onOpen: onOpen);
    }
  }
}

/// Small card with this week's Jumu'ah times and a link to S4.
class _JumuahPreview extends StatelessWidget {
  const _JumuahPreview({required this.info, required this.today, this.onOpen});

  final JumuahInfo info;
  final DateTime today;
  final VoidCallback? onOpen;

  String get _when {
    final friday = PrayerService.nextFriday(today);
    if (PrayerService.isSameDay(friday, today)) return 'Today';
    final tomorrow = today.add(const Duration(days: 1));
    if (PrayerService.isSameDay(friday, tomorrow)) {
      return 'Tomorrow · ${DateFormatter.dayMonth(friday)}';
    }
    return DateFormatter.full(friday);
  }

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
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mosque_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
              const Gap(AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_when, style: AppTextStyles.title),
                    const Gap(2),
                    Text(
                      'Khutbah ${info.khutbahTime} · Salah ${info.salahTime}',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(AppSpacing.md),
          SecondaryButton(label: "Jumu'ah details", onPressed: onOpen),
        ],
      ),
    );
  }
}

/// The newest announcements with their loading, empty and error states.
class _LatestAnnouncements extends StatelessWidget {
  const _LatestAnnouncements();

  @override
  Widget build(BuildContext context) {
    final announcements = context.watch<AnnouncementProvider>();
    switch (announcements.status) {
      case LoadStatus.loading:
        return const LoadingPanel(message: 'Loading announcements…');
      case LoadStatus.error:
        return ErrorPanel(
          title: 'Could not load announcements',
          message: announcements.errorMessage ?? '',
          onRetry: announcements.retry,
        );
      case LoadStatus.ready:
        final latest = announcements.visibleAnnouncements
            .take(HomeScreen.previewCount)
            .toList();
        if (latest.isEmpty) {
          return const Text(
            'No announcements right now.',
            style: AppTextStyles.bodySecondary,
          );
        }
        return Column(
          children: [
            for (final announcement in latest)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AnnouncementTile(
                  announcement: announcement,
                  onTap: () => Navigator.of(context).pushNamed(
                    AppRoutes.announcementDetail,
                    arguments: announcement,
                  ),
                ),
              ),
          ],
        );
    }
  }
}
