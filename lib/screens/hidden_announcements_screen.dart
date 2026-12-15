import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/announcement.dart';
import '../providers/announcement_provider.dart';
import '../providers/load_status.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';
import '../widgets/data_state.dart';
import '../widgets/empty_state.dart';
import '../widgets/responsive_scroll_body.dart';

class HiddenAnnouncementsScreen extends StatelessWidget {
  const HiddenAnnouncementsScreen({super.key});

  void _showAgain(BuildContext context, Announcement announcement) {
    context.read<AnnouncementProvider>().unhide(announcement.id);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text('"${announcement.title}" is visible again')),
    );
  }

  void _showAllAgain(BuildContext context) {
    context.read<AnnouncementProvider>().unhideAll();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(content: Text('All announcements are visible again')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AnnouncementProvider>();
    final hidden = provider.hiddenAnnouncements;

    Widget body;
    switch (provider.status) {
      case LoadStatus.loading:
        body = const LoadingPanel(message: 'Loading announcements…');
      case LoadStatus.error:
        body = ErrorPanel(
          title: 'Could not load announcements',
          message: provider.errorMessage ?? '',
          onRetry: provider.retry,
        );
      case LoadStatus.ready:
        body = hidden.isEmpty
            ? const EmptyState(
                icon: Icons.visibility_outlined,
                title: 'Nothing hidden',
                message: 'Announcements you hide on this device appear here, '
                    'so you can show them again.',
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Hidden only on this device. Tap "Show again" to put an '
                    'announcement back in the list.',
                    style: AppTextStyles.bodySecondary,
                  ),
                  const Gap(AppSpacing.md),
                  for (final announcement in hidden)
                    Padding(
                      key: ValueKey(announcement.id),
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _HiddenCard(
                        announcement: announcement,
                        onShowAgain: () => _showAgain(context, announcement),
                      ),
                    ),
                ],
              );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hidden announcements'),
        actions: [
          if (hidden.isNotEmpty)
            TextButton(
              onPressed: () => _showAllAgain(context),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: AppTextStyles.link,
              ),
              child: const Text('Show all again'),
            ),
        ],
      ),
      body: ResponsiveScrollBody(child: body),
    );
  }
}

class _HiddenCard extends StatelessWidget {
  const _HiddenCard({required this.announcement, required this.onShowAgain});

  final Announcement announcement;
  final VoidCallback onShowAgain;

  @override
  Widget build(BuildContext context) {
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(announcement.title, style: AppTextStyles.title),
                  const Gap(AppSpacing.xs),
                  Text(
                    '${announcement.category.label} · '
                    '${DateFormatter.medium(announcement.publishedAt)}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onShowAgain,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: AppTextStyles.link,
              ),
              child: const Text('Show again'),
            ),
          ],
        ),
      ),
    );
  }
}
