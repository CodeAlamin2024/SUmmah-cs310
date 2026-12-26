import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'models/announcement.dart';
import 'models/jumuah_info.dart';
import 'models/prayer_schedule.dart';
import 'providers/announcement_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/connection_provider.dart';
import 'providers/jumuah_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/timetable_provider.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/admin_gate.dart';
import 'screens/admin_sign_in_screen.dart';
import 'screens/announcement_detail_screen.dart';
import 'screens/announcement_form_screen.dart';
import 'screens/create_account_screen.dart';
import 'screens/hidden_announcements_screen.dart';
import 'screens/jumuah_form_screen.dart';
import 'screens/main_shell.dart';
import 'screens/profile_screen.dart';
import 'screens/setup_error_screen.dart';
import 'screens/timetable_form_screen.dart';
import 'services/app_services.dart';
import 'utils/app_routes.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on Object catch (error) {
    // Show what is wrong (usually a missing `flutterfire configure`)
    // instead of crashing on a blank screen.
    runApp(SetupErrorApp(details: error.toString()));
    return;
  }
  runApp(SummahApp(services: AppServices.firebase()));
}

class SummahApp extends StatelessWidget {
  const SummahApp({super.key, required this.services, this.home});

  /// The data services. Firebase in the app, in-memory fakes in the tests.
  final AppServices services;

  /// Opens this screen instead of the tabs (used by the widget tests).
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        ChangeNotifierProvider(create: (_) => AuthProvider(services.auth)),
        ChangeNotifierProxyProvider<AuthProvider, ProfileProvider>(
          create: (_) => ProfileProvider(services.profile),
          update: (_, auth, profile) => profile!..watchUser(auth.user?.uid),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              ConnectionProvider(services.connection, services.preferences),
        ),
        ChangeNotifierProxyProvider<ConnectionProvider, TimetableProvider>(
          create: (_) => TimetableProvider(
            services.timetable,
            prayerTimes: services.prayerTimes,
            adhanCache: services.adhanCache,
          ),
          update: (_, connection, timetable) =>
              timetable!..updateConnection(offline: connection.isOffline),
        ),
        ChangeNotifierProvider(
          create: (_) => AnnouncementProvider(
            services.announcements,
            services.preferences,
          ),
        ),
        ChangeNotifierProvider(create: (_) => JumuahProvider(services.masjid)),
      ],
      child: MaterialApp(
        title: 'SUmmah',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: home,
        initialRoute: home == null ? AppRoutes.shell : null,
        routes: {
          if (home == null)
            AppRoutes.shell: (_) => const MainShell(), // S1–S4 tabs
          AppRoutes.announcementDetail: (_) =>
              const AnnouncementDetailScreen(), // S3.1
          AppRoutes.hiddenAnnouncements: (_) =>
              const HiddenAnnouncementsScreen(),
          AppRoutes.adminSignIn: (_) => const AdminSignInScreen(), // S5
          AppRoutes.createAccount: (_) => const CreateAccountScreen(), // S6
          // S7 is protected: signed-out users see the sign-in screen instead.
          AppRoutes.adminDashboard: (_) =>
              const AdminGate(child: AdminDashboardScreen()),
          AppRoutes.profile: (_) => const AdminGate(child: ProfileScreen()),
        },
        // S8 and S9 take an optional item to edit, so they are built here.
        onGenerateRoute: (settings) {
          if (settings.name == AppRoutes.announcementForm) {
            final existing = settings.arguments as Announcement?;
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) => AdminGate(
                child: AnnouncementFormScreen(initialAnnouncement: existing),
              ),
            );
          }
          if (settings.name == AppRoutes.timetableForm) {
            final existing = settings.arguments as DaySchedule?;
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) =>
                  AdminGate(child: TimetableFormScreen(schedule: existing)),
            );
          }
          if (settings.name == AppRoutes.jumuahForm) {
            final existing = settings.arguments as JumuahInfo?;
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) =>
                  AdminGate(child: JumuahFormScreen(initialInfo: existing)),
            );
          }
          return null;
        },
      ),
    );
  }
}
