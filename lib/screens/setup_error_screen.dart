import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';
import '../widgets/responsive_scroll_body.dart';

/// Shown instead of the app when Firebase could not start, usually because
/// `flutterfire configure` has not been run on this copy of the project.
class SetupErrorApp extends StatelessWidget {
  const SetupErrorApp({super.key, required this.details});

  final String details;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SUmmah',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        body: SafeArea(
          child: ResponsiveScrollBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 40,
                  color: AppColors.error,
                ),
                const Gap(AppSpacing.lg),
                const Text(
                  'SUmmah could not connect to Firebase',
                  style: AppTextStyles.h1,
                ),
                const Gap(AppSpacing.md),
                const Text(
                  'Run `flutterfire configure` in the project folder, then '
                  'start the app again. The README explains each step.',
                  style: AppTextStyles.body,
                ),
                const Gap(AppSpacing.lg),
                Text(details, style: AppTextStyles.caption),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
