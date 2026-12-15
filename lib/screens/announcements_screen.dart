import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/announcement.dart';
import '../providers/announcement_provider.dart';
import '../providers/load_status.dart';
import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../widgets/announcement_card.dart';
import '../widgets/data_state.dart';
import '../widgets/empty_state.dart';
import '../widgets/responsive_scroll_body.dart';
import '../widgets/undo_snack_bar.dart';

/// S3 – Announcements.
///
/// The masjid's announcements from Firestore, as Cards students can filter
/// by category, open (S3.1) and hide on their own device (close button or
/// swipe, with Undo). The selected filter and the hidden announcements are
/// saved with Shared Preferences, so they are restored when the app is
/// reopened. Loading, error and empty states are handled.
///
/// This widget is a tab body: the bottom navigation bar is provided by the
/// parent shell, so there is no Scaffold here.
class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AnnouncementProvider>();
    final filter = provider.filter;

    return SafeArea(
      bottom: false,
      child: ResponsiveScrollBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Announcements', style: AppTextStyles.h1),
                ),
                if (provider.hiddenAnnouncements.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.hiddenAnnouncements),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                    icon: const Icon(Icons.visibility_off_outlined, size: 18),
                    label: Text(
                      'Hidden (${provider.hiddenAnnouncements.length})',
                    ),
                  ),
              ],
            ),
            const Gap(AppSpacing.xs),
            const Text(
              'News and events from the masjid',
              style: AppTextStyles.bodySecondary,
            ),
            const Gap(AppSpacing.lg),
            _CategoryFilters(selected: filter, onSelected: provider.setFilter),
            const Gap(AppSpacing.md),
            ..._content(context, provider, filter),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    AnnouncementProvider provider,
    AnnouncementCategory? filter,
  ) {
    switch (provider.status) {
      case LoadStatus.loading:
        return const [LoadingPanel(message: 'Loading announcements…')];
      case LoadStatus.error:
        return [
          ErrorPanel(
            title: 'Could not load announcements',
            message: provider.errorMessage ?? '',
            onRetry: provider.retry,
          ),
        ];
      case LoadStatus.ready:
        final items = provider.filteredAnnouncements;
        if (items.isEmpty) {
          final canShowAll = filter != null || provider.hasHiddenAnnouncements;
          return [
            EmptyState(
              icon: Icons.campaign_outlined,
              title: 'No announcements here',
              message: filter == null
                  ? 'There is nothing new from the masjid right now.'
                  : 'There are no ${filter.label} announcements to show.',
              actionLabel: canShowAll ? 'Show all' : null,
              onAction: provider.showAll,
            ),
          ];
        }
        return [
          for (final announcement in items)
            Padding(
              key: ValueKey(announcement.id),
              padding: const EdgeInsets.only(bottom: AppSpacing.md - 2),
              child: AnnouncementCard(
                announcement: announcement,
                onTap: () => openAnnouncement(context, announcement),
                onHide: () => hideAnnouncement(context, announcement),
              ),
            ),
        ];
    }
  }
}

/// Opens the full announcement (S3.1).
void openAnnouncement(BuildContext context, Announcement announcement) {
  Navigator.of(
    context,
  ).pushNamed(AppRoutes.announcementDetail, arguments: announcement);
}

/// Hides an announcement on this device (saved in Shared Preferences) and
/// offers Undo. Used on S3, S3.1 and S4.
void hideAnnouncement(BuildContext context, Announcement announcement) {
  final provider = context.read<AnnouncementProvider>();
  provider.hide(announcement.id);
  showUndoSnackBar(
    context,
    message: 'Announcement hidden on this device',
    onUndo: () => provider.unhide(announcement.id),
  );
}

/// "All" plus one chip per category. Scrolls sideways on narrow phones.
class _CategoryFilters extends StatelessWidget {
  const _CategoryFilters({required this.selected, required this.onSelected});

  final AnnouncementCategory? selected;
  final ValueChanged<AnnouncementCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChip(
            label: 'All',
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final category in AnnouncementCategory.values)
            _FilterChip(
              label: category.label,
              selected: selected == category,
              onTap: () => onSelected(category),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm - 2),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (value) => onTap(),
        showCheckmark: false,
        labelStyle: AppTextStyles.label.copyWith(
          color: selected ? AppColors.textOnPrimary : AppColors.textPrimary,
        ),
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primary,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
        shape: const StadiumBorder(),
      ),
    );
  }
}
