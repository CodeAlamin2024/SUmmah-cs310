import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:summah/models/adhan_times.dart';
import 'package:summah/models/announcement.dart';
import 'package:summah/models/announcement_draft.dart';
import 'package:summah/models/app_user.dart';
import 'package:summah/models/jumuah_info.dart';
import 'package:summah/models/prayer_schedule.dart';
import 'package:summah/services/adhan_cache_service.dart';
import 'package:summah/services/announcement_service.dart';
import 'package:summah/services/app_services.dart';
import 'package:summah/services/auth_service.dart';
import 'package:summah/services/connection_service.dart';
import 'package:summah/services/masjid_service.dart';
import 'package:summah/services/link_service.dart';
import 'package:summah/services/prayer_times_api.dart';
import 'package:summah/services/preferences_service.dart';
import 'package:summah/services/profile_service.dart';
import 'package:summah/services/prayer_service.dart';
import 'package:summah/services/seed_service.dart';
import 'package:summah/services/service_exception.dart';
import 'package:summah/services/timetable_service.dart';

// In-memory stand-ins for the Firebase services, so the widget tests run
// without a network or a Firebase project. They behave like the real ones:
// streams that emit the current data and every change, and readable
// ServiceException messages for failures.

const testAdmin = AppUser(
  uid: 'uid-admin',
  email: 'admin@summah.test',
  fullName: 'Test Admin',
);
const testPassword = 'password123';

/// Fake services plus direct access to their contents for assertions.
class TestServices {
  TestServices({
    FakeAuthService? auth,
    FakeAnnouncementService? announcements,
    FakeTimetableService? timetable,
    FakeMasjidService? masjid,
    InMemoryPreferences? preferences,
    FakeProfileService? profile,
    FakePrayerTimesApi? prayerTimes,
    InMemoryAdhanCache? adhanCache,
    FakeLinkService? links,
    FakeConnectionService? connection,
  }) : auth = auth ?? FakeAuthService(),
       announcements = announcements ?? FakeAnnouncementService(),
       timetable = timetable ?? FakeTimetableService(),
       masjid = masjid ?? FakeMasjidService(),
       preferences = preferences ?? InMemoryPreferences(),
       profile = profile ?? FakeProfileService(),
       prayerTimes = prayerTimes ?? FakePrayerTimesApi(),
       adhanCache = adhanCache ?? InMemoryAdhanCache(),
       links = links ?? FakeLinkService(),
       connection = connection ?? FakeConnectionService() {
    this.profile.auth = this.auth;
  }

  final FakeAuthService auth;
  final FakeAnnouncementService announcements;
  final FakeTimetableService timetable;
  final FakeMasjidService masjid;
  final InMemoryPreferences preferences;
  final FakeProfileService profile;
  final FakePrayerTimesApi prayerTimes;
  final InMemoryAdhanCache adhanCache;
  final FakeLinkService links;
  final FakeConnectionService connection;

  AppServices get app => AppServices(
    auth: auth,
    announcements: announcements,
    timetable: timetable,
    masjid: masjid,
    preferences: preferences,
    profile: profile,
    prayerTimes: prayerTimes,
    adhanCache: adhanCache,
    links: links,
    connection: connection,
  );

  /// Services filled from `assets/seed/sample_data.json` by the real
  /// [SeedService], around [today] (Türkiye time by default). The test
  /// admin's account exists but is signed out unless [signedIn] is true.
  static Future<TestServices> seeded({
    DateTime? today,
    bool signedIn = false,
  }) async {
    final services = TestServices();
    services.auth.addAccount(testAdmin, testPassword);
    services.profile.profiles[testAdmin.uid] = testAdmin;
    await SeedService(
      announcements: services.announcements,
      timetable: services.timetable,
      masjid: services.masjid,
      bundle: FileAssetBundle(),
    ).addSampleData(
      author: testAdmin,
      today: today ?? PrayerService.todayInTurkey(),
    );
    if (signedIn) services.auth.signInAs(testAdmin);
    return services;
  }
}

/// Reads assets straight from the project folder (tests run from its root).
class FileAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

class FakeAuthService implements AuthService {
  final Map<String, String> _passwords = {};
  final Map<String, AppUser> _users = {};
  final StreamController<AppUser?> _changes = StreamController.broadcast();
  AppUser? _current;

  void addAccount(AppUser user, String password) {
    _users[user.email] = user;
    _passwords[user.email] = password;
  }

  /// Starts a test with a restored session, as if the app was reopened.
  void signInAs(AppUser user) {
    _current = user;
    _changes.add(user);
  }

  @override
  Stream<AppUser?> userChanges() async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final user = _users[email.trim()];
    if (user == null || _passwords[email.trim()] != password) {
      throw ServiceException(
        FirebaseAuthService.messageFor('invalid-credential'),
      );
    }
    signInAs(user);
    return user;
  }

  @override
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final key = email.trim();
    if (_users.containsKey(key)) {
      throw ServiceException(
        FirebaseAuthService.messageFor('email-already-in-use'),
      );
    }
    final user = AppUser(
      uid: 'uid-$key',
      email: key,
      fullName: fullName.trim(),
    );
    addAccount(user, password);
    signInAs(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _changes.add(null);
  }

  final List<String> passwordResets = [];

  @override
  Future<void> sendPasswordReset(String email) async {
    if (email.trim().isEmpty) {
      throw ServiceException(FirebaseAuthService.messageFor('missing-email'));
    }
    passwordResets.add(email.trim());
  }
}

/// Shared behaviour for the fake data services: a stream that sends the
/// current data first and then every change, or an error / no data at all
/// to test the error and loading states.
abstract class _FakeSource<T> {
  final StreamController<T> _changes = StreamController.broadcast();

  /// When set, watching fails with this error (error state).
  Object? loadError;

  /// When true, watching never sends data (loading state).
  bool neverLoads = false;

  T get snapshot;

  Stream<T> watch() async* {
    final error = loadError;
    if (error != null) throw error;
    if (neverLoads) {
      yield* StreamController<T>().stream;
      return;
    }
    yield snapshot;
    yield* _changes.stream;
  }

  void emit() => _changes.add(snapshot);
}

class FakeAnnouncementService extends _FakeSource<List<Announcement>>
    implements AnnouncementService {
  final List<Announcement> items = [];
  int _nextId = 1;

  Future<void>? createDelay;
  bool offline = false;

  @override
  List<Announcement> get snapshot =>
      [...items]..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

  @override
  Stream<List<Announcement>> watchAnnouncements() => watch();

  @override
  Future<Announcement> create(Announcement announcement) async {
    await createDelay;
    final saved = announcement.copyWith(id: 'a${_nextId++}');
    items.add(saved);
    emit();
    if (offline) throw const WriteQueuedException();
    return saved;
  }

  @override
  Future<void> update(Announcement announcement) async {
    final index = items.indexWhere((a) => a.id == announcement.id);
    if (index == -1) {
      throw const ServiceException('That item no longer exists.');
    }
    items[index] = announcement;
    emit();
  }

  @override
  Future<void> delete(String id) async {
    items.removeWhere((a) => a.id == id);
    emit();
  }
}

class FakeTimetableService extends _FakeSource<List<DaySchedule>>
    implements TimetableService {
  final Map<String, DaySchedule> days = {};

  DaySchedule? dayFor(DateTime date) => days[DaySchedule.dateKeyFor(date)];

  @override
  List<DaySchedule> get snapshot =>
      days.values.toList()..sort((a, b) => a.date.compareTo(b.date));

  @override
  Stream<List<DaySchedule>> watchDays() => watch();

  @override
  Future<void> saveDay(DaySchedule day, {DateTime? replacing}) async {
    if (replacing != null) days.remove(DaySchedule.dateKeyFor(replacing));
    days[day.dateKey] = day;
    emit();
  }

  @override
  Future<void> deleteDay(DateTime date) async {
    days.remove(DaySchedule.dateKeyFor(date));
    emit();
  }
}

class FakeMasjidService extends _FakeSource<JumuahInfo?>
    implements MasjidService {
  JumuahInfo? info;

  @override
  JumuahInfo? get snapshot => info;

  @override
  Stream<JumuahInfo?> watchJumuah() => watch();

  @override
  Future<void> saveJumuah(JumuahInfo info) async {
    this.info = info;
    emit();
  }
}

class InMemoryPreferences implements PreferencesService {
  String? filter;
  List<String> hiddenIds = [];

  @override
  Future<String?> loadAnnouncementFilter() async => filter;

  @override
  Future<void> saveAnnouncementFilter(String? category) async =>
      filter = category;

  @override
  Future<List<String>> loadHiddenAnnouncementIds() async => hiddenIds;

  @override
  Future<void> saveHiddenAnnouncementIds(List<String> ids) async =>
      hiddenIds = [...ids];

  DateTime? lastUpdated;
  final Map<String, AnnouncementDraft> drafts = {};

  @override
  Future<DateTime?> loadLastUpdated() async => lastUpdated;

  @override
  Future<void> saveLastUpdated(DateTime time) async => lastUpdated = time;

  @override
  Future<AnnouncementDraft?> loadDraft(String uid) async => drafts[uid];

  @override
  Future<void> saveDraft(String uid, AnnouncementDraft draft) async {
    if (draft.isEmpty) {
      drafts.remove(uid);
    } else {
      drafts[uid] = draft;
    }
  }
}

class FakeProfileService implements ProfileService {
  final Map<String, AppUser> profiles = {};
  final StreamController<void> _changes = StreamController.broadcast();
  FakeAuthService? auth;

  Object? loadError;

  @override
  Stream<AppUser?> watchProfile(String uid) async* {
    final error = loadError;
    if (error != null) throw error;
    yield profiles[uid];
    yield* _changes.stream.map((_) => profiles[uid]);
  }

  @override
  Future<void> saveProfile(AppUser profile) async {
    profiles[profile.uid] = profile;
    _changes.add(null);
    final signedIn = auth?.currentUser;
    if (signedIn != null && signedIn.uid == profile.uid) {
      auth!.signInAs(profile);
    }
  }
}

class FakePrayerTimesApi implements PrayerTimesApi {
  final Map<String, List<AdhanTimes>> months = {};
  final List<String> requests = [];
  Object? error;

  void addDay(AdhanTimes day) {
    months.putIfAbsent('${day.date.year}-${day.date.month}', () => []).add(day);
  }

  @override
  Future<List<AdhanTimes>> fetchMonth(int year, int month) async {
    requests.add('$year-$month');
    final failure = error;
    if (failure != null) throw failure;
    return months['$year-$month'] ?? const [];
  }
}

class InMemoryAdhanCache implements AdhanCacheService {
  final Map<String, SavedAdhanMonth> months = {};

  @override
  Future<SavedAdhanMonth?> loadMonth(int year, int month) async =>
      months['$year-$month'];

  @override
  Future<void> saveMonth(int year, int month, List<AdhanTimes> days) async {
    months['$year-$month'] = SavedAdhanMonth(
      days: days,
      savedAt: DateTime.now(),
    );
  }
}

class FakeConnectionService extends _FakeSource<bool>
    implements ConnectionService {
  bool online = true;

  @override
  bool get snapshot => online;

  @override
  Stream<bool> watchOnline() => watch();

  void setOnline(bool value) {
    online = value;
    emit();
  }
}

class FakeLinkService implements LinkService {
  final List<Uri> opened = [];
  bool succeeds = true;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return succeeds;
  }
}
