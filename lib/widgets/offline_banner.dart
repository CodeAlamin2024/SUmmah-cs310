import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/connection_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/date_format.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final connection = context.watch<ConnectionProvider>();
    if (!connection.isOffline) return const SizedBox.shrink();

    final updated = connection.lastUpdated;
    final message = updated == null
        ? 'No connection. The data may be out of date.'
        : 'No connection. Showing saved data from '
              '${DateFormatter.medium(updated)}, '
              '${DateFormatter.time(updated)}.';

    return Container(
      width: double.infinity,
      color: AppColors.nextPrayerBackground,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 18,
            color: AppColors.primary,
          ),
          const Gap(AppSpacing.sm),
          Expanded(child: Text(message, style: AppTextStyles.caption)),
        ],
      ),
    );
  }
}
