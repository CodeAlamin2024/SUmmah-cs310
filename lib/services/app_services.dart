import 'adhan_cache_service.dart';
import 'announcement_service.dart';
import 'auth_service.dart';
import 'connection_service.dart';
import 'masjid_service.dart';
import 'link_service.dart';
import 'prayer_times_api.dart';
import 'preferences_service.dart';
import 'profile_service.dart';
import 'seed_service.dart';
import 'timetable_service.dart';

/// Every data service the app uses, created in one place.
///
/// `main.dart` passes [AppServices.firebase] to the app; the tests pass
/// in-memory fakes instead, so no screen or provider depends on Firebase
/// directly.
class AppServices {
  const AppServices({
    required this.auth,
    required this.announcements,
    required this.timetable,
    required this.masjid,
    required this.preferences,
    required this.profile,
    required this.prayerTimes,
    required this.adhanCache,
    required this.links,
    required this.connection,
  });

  /// The real services: Firebase Authentication, Cloud Firestore and
  /// Shared Preferences.
  factory AppServices.firebase() {
    return AppServices(
      auth: FirebaseAuthService(),
      announcements: FirestoreAnnouncementService(),
      timetable: FirestoreTimetableService(),
      masjid: FirestoreMasjidService(),
      preferences: SharedPreferencesService(),
      profile: FirestoreProfileService(),
      prayerTimes: AladhanPrayerTimesApi(),
      adhanCache: SharedPreferencesAdhanCache(),
      links: UrlLauncherLinkService(),
      connection: FirestoreConnectionService(),
    );
  }

  final AuthService auth;
  final AnnouncementService announcements;
  final TimetableService timetable;
  final MasjidService masjid;
  final PreferencesService preferences;
  final ProfileService profile;
  final PrayerTimesApi prayerTimes;
  final AdhanCacheService adhanCache;
  final LinkService links;
  final ConnectionService connection;

  /// Loads the sample records through the services above.
  SeedService get seed => SeedService(
    announcements: announcements,
    timetable: timetable,
    masjid: masjid,
  );
}
