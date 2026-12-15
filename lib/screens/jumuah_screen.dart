import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/announcement.dart';
import '../models/jumuah_info.dart';
import '../providers/announcement_provider.dart';
import '../providers/jumuah_provider.dart';
import '../providers/load_status.dart';
import '../services/app_services.dart';
import '../services/prayer_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../widgets/data_state.dart';
import '../widgets/empty_state.dart';
import '../widgets/friday_update_card.dart';
import '../widgets/info_row.dart';
import '../widgets/responsive_scroll_body.dart';
import '../widgets/section_header.dart';
import 'announcements_screen.dart';

/// S4 – Jumu'ah tab.
///
/// Shows this Friday's khutbah / salah times, a bundled (local) masjid image,
/// location + khutbah info and congregation notices, all read from the
/// `masjid/jumuah` document in Firestore through [JumuahProvider]. Below them
/// are the Friday updates: announcements in the Jumu'ah category, as Cards
/// that can be hidden on this device (with Undo).
///
/// This widget is a tab body: the bottom navigation bar is provided by
/// the parent shell, so there is no Scaffold here.
class JumuahScreen extends StatelessWidget {
  const JumuahScreen({super.key, this.onSeeAllUpdates, this.onOpenUpdate});

  /// "All Friday updates >" – the shell switches to the Announcements tab
  /// with the Jumu'ah filter.
  final VoidCallback? onSeeAllUpdates;

  /// Tapping a card – opens the announcement detail screen (S3.1).
  final ValueChanged<Announcement>? onOpenUpdate;

  /// Icons for the congregation notices, in order. Fixed app content; the
  /// notice texts come from Firestore.
  static const List<IconData> noticeIcons = [
    Icons.schedule,
    Icons.groups_outlined,
    Icons.do_not_disturb_on_outlined,
    Icons.info_outline,
  ];

  @override
  Widget build(BuildContext context) {
    final jumuah = context.watch<JumuahProvider>();
    final info = jumuah.info;
    final today = PrayerService.todayInTurkey();

    return SafeArea(
      bottom: false,
      child: ResponsiveScrollBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text("Jumu'ah", style: AppTextStyles.h1),
            const Gap(AppSpacing.lg),
            if (jumuah.status == LoadStatus.loading)
              const LoadingPanel(message: "Loading Jumu'ah details…")
            else if (jumuah.status == LoadStatus.error)
              ErrorPanel(
                title: "Could not load Jumu'ah details",
                message: jumuah.errorMessage ?? '',
                onRetry: jumuah.retry,
              )
            else if (info == null)
              const EmptyState(
                icon: Icons.mosque_outlined,
                title: "No Jumu'ah details yet",
                message: "This week's khutbah and salah times have not been "
                    'published. Please check back later.',
              )
            else ...[
              _FridayHeroCard(info: info, today: today),
              const Gap(AppSpacing.lg),
              const _MasjidImage(),
              const Gap(AppSpacing.lg),
              InfoRow(
                icon: Icons.location_on_outlined,
                title: info.locationName,
                description: info.locationNote,
              ),
              const Gap(AppSpacing.md),
              InfoRow(
                icon: Icons.record_voice_over_outlined,
                title: 'Khutbah',
                description: info.khutbahNote,
              ),
              const Gap(AppSpacing.md),
              _KhutbahLinks(info: info),
              if (info.notices.isNotEmpty) ...[
                const Gap(AppSpacing.xl),
                const SectionHeader(title: 'Congregation notices'),
                const Gap(AppSpacing.sm),
                _NoticesCard(notices: info.notices),
              ],
            ],
            const Gap(AppSpacing.xl),
            SectionHeader(
              title: 'Friday updates',
              actionLabel: 'All Friday updates',
              onAction: onSeeAllUpdates,
            ),
            const Gap(AppSpacing.sm),
            _FridayUpdates(onOpenUpdate: onOpenUpdate),
          ],
        ),
      ),
    );
  }
}

class _KhutbahLinks extends StatelessWidget {
  const _KhutbahLinks({required this.info});

  final JumuahInfo info;

  static final Uri diyanetArchive = Uri.parse(
    'https://www.turkiye.gov.tr/diyanet-isleri-cuma-ve-bayram-hutbeleri',
  );

  Future<void> _open(BuildContext context, String link) async {
    final messenger = ScaffoldMessenger.of(context);
    final links = context.read<AppServices>().links;
    final uri = Uri.tryParse(link);
    final opened = uri != null && await links.open(uri);
    if (!opened) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final turkish = info.khutbahUrlTr;
    final english = info.khutbahUrlEn;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Read this week's khutbah", style: AppTextStyles.title),
            const Gap(AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                if (turkish != null)
                  OutlinedButton.icon(
                    onPressed: () => _open(context, turkish),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('Turkish'),
                  ),
                if (english != null)
                  OutlinedButton.icon(
                    onPressed: () => _open(context, english),
                    icon: const Icon(Icons.translate, size: 18),
                    label: const Text('English'),
                  ),
                TextButton(
                  onPressed: () => _open(context, diyanetArchive.toString()),
                  child: const Text("All khutbahs (Diyanet)"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Announcements in the Jumu'ah category, with loading, error and empty
/// states. The X button hides one on this device and offers Undo.
class _FridayUpdates extends StatelessWidget {
  const _FridayUpdates({this.onOpenUpdate});

  final ValueChanged<Announcement>? onOpenUpdate;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AnnouncementProvider>();
    switch (provider.status) {
      case LoadStatus.loading:
        return const LoadingPanel(message: 'Loading Friday updates…');
      case LoadStatus.error:
        return ErrorPanel(
          title: 'Could not load Friday updates',
          message: provider.errorMessage ?? '',
          onRetry: provider.retry,
        );
      case LoadStatus.ready:
        final updates = provider.visibleIn(AnnouncementCategory.jumuah);
        if (updates.isEmpty) return const _EmptyUpdates();
        final open = onOpenUpdate;
        return Column(
          children: [
            for (final update in updates)
              Padding(
                key: ValueKey(update.id),
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: FridayUpdateCard(
                  update: update,
                  onRemove: () => hideAnnouncement(context, update),
                  onTap: open == null ? null : () => open(update),
                ),
              ),
          ],
        );
    }
  }
}

/// Dark green card with the date and times of this Friday's prayer.
class _FridayHeroCard extends StatelessWidget {
  const _FridayHeroCard({required this.info, required this.today});

  final JumuahInfo info;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final friday = PrayerService.nextFriday(today);
    final isToday = PrayerService.isSameDay(friday, today);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl - 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isToday ? 'Today' : 'This Friday', style: AppTextStyles.overline),
          const Gap(AppSpacing.xs),
          // scaleDown keeps the long date on one line on narrow phones
          // instead of overflowing.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(DateFormatter.long(friday),
                style: AppTextStyles.display),
          ),
          const Gap(AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.xxl,
            runSpacing: AppSpacing.md,
            children: [
              _TimeBlock(label: 'Khutbah', time: info.khutbahTime),
              _TimeBlock(label: 'Salah', time: info.salahTime),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  const _TimeBlock({required this.label, required this.time});

  final String label;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: AppTextStyles.caption
                .copyWith(color: AppColors.textOnPrimaryMuted)),
        Text(time, style: AppTextStyles.display.copyWith(fontSize: 22)),
      ],
    );
  }
}

/// Local (bundled) image of the masjid – satisfies the "local image" requirement.
class _MasjidImage extends StatelessWidget {
  const _MasjidImage();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: AspectRatio(
        aspectRatio: 12 / 5,
        child: Image.asset(
          'assets/images/jumuah_mosque.png',
          fit: BoxFit.cover,
          semanticLabel: "Illustration of Sabancı University Masjid",
        ),
      ),
    );
  }
}

class _NoticesCard extends StatelessWidget {
  const _NoticesCard({required this.notices});

  final List<String> notices;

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
          for (var i = 0; i < notices.length; i++) ...[
            if (i > 0) const Gap(AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  JumuahScreen.noticeIcons[i % JumuahScreen.noticeIcons.length],
                  size: 18,
                  color: AppColors.primary,
                ),
                const Gap(AppSpacing.sm),
                Expanded(
                  child: Text(notices[i], style: AppTextStyles.body),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyUpdates extends StatelessWidget {
  const _EmptyUpdates();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.inbox_outlined, color: AppColors.textSecondary),
          Gap(AppSpacing.sm),
          Text(
            'No Friday updates to show.',
            style: AppTextStyles.bodySecondary,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
