# SUmmah

**CS310 Mobile Application Development – Group 35**

SUmmah is a Flutter app for Sabancı University students to see their campus
masjid's prayer and iqamah times, follow a live countdown to the next prayer,
check Jumu'ah information and read masjid announcements. Masjid volunteers
sign in to a small admin area to publish announcements and edit the
timetable.

## Project status

**Step 3 – Data integration and core functionality (complete).** The app
uses two data sources: **Cloud Firestore** for everything the masjid
manages, and the **AlAdhan REST API** (Diyanet calculation method) for daily
adhan times. Admins sign in with **Firebase
Authentication** (email and password), shared state is managed with
**Provider**, and the selected announcement filter and hidden announcements
are saved with **Shared Preferences**. Admins can edit this week's Jumu'ah
details (S10) and their own profile (S11). The timetable is illustrative sample
data and must be verified with the masjid administration before real-world
use.

**Step 5 – Persistence, testing and final build.** The app keeps its data on
the device, works without a connection, shows when data may be out of date
and runs as an Android release build. See
[Persistence and offline support](#persistence-and-offline-support).

## Group details

**Group number:** 35

| Member | Student ID |
| --- | --- |
| Alamin Bawa Idris | 32769 |
| Mustafa EsadHasozhan | 33800 |

Omer Faruk Eliuz (32592) was a member until Step 2.2.

**Assigned TA:** Zenia Mazhar

**Step 1 coordinator:** Alamin Bawa Idris · **Step 3 coordinator:** Alamin Bawa Idris

### Responsibilities

| Step | Person | Work |
| --- | --- | --- |
| 1 | Alamin Bawa Idris | Application overview, feature scope, proposal integration |
| 1 | Omer Faruk Eliuz | Data requirements and technical challenges |
| 1 | Mustafa EsadHasozhan | GitHub repository, README, .gitignore, repository verification |
| 2.2 | Alamin Bawa Idris | S1 Home, S2 Prayer timetable, S3 Announcements (+ S3.1 detail) |
| 2.2 | Mustafa EsadHasozhan | S4 Jumu'ah, S5 Admin sign in, S6 Create account |
| 2.2 | Omer Faruk Eliuz | S7 Admin dashboard, S8 Announcement form, S9 Timetable form |
| 3 | Alamin Bawa Idris | Firebase integration, models, services, providers, authentication, CRUD, Shared Preferences |
| 3 | Mustafa EsadHasozhan | Jumu'ah form (S10): admins edit `masjid/jumuah` through `JumuahProvider`; admin profile (S11): `ProfileService` + `ProfileProvider` reading and saving `users/{uid}`; AlAdhan REST API for adhan times merged in `TimetableProvider`; password reset email on S5; event date, time and location on S8 for Events; Turkish and English khutbah links on S10 and S4; Hidden announcements screen to show hidden announcements again; tests for all |
| 5 | Mustafa EsadHasozhan | Saved adhan times, offline banner, refresh after reconnecting, announcement drafts, offline publishing fix, form fixes, internet permission, app name and icon; tests for these |

Planning notes from Step 2.1 are in [`docs/step2/`](docs/step2/).

## Requirements

- Flutter **3.50.0** stable with Dart **3.14.0** (any Flutter ≥ 3.44 works)
- An Android emulator, iOS simulator or Chrome
- A Firebase project (see below) — the configuration for ours is already in
  the repository

## Run

```bash
git clone https://github.com/CodeAlamin2024/SUmmah-cs310.git
cd SUmmah-cs310
flutter pub get
flutter run            # Android emulator / iOS simulator, or: flutter run -d chrome
```

The Firebase configuration files for our project (`lib/firebase_options.dart`,
`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`,
`firebase.json`) are committed, so the app connects to our database without
any extra setup. They contain only the public client configuration; no
private keys or service-account files are in the repository.

**Admin area:** tap the shield icon at the top of Home. Create an account on
S6 or use the test account given in our Step 3 PDF (it is not stored in this
public repository). An admin who reopens the app stays signed in.

**Sample data:** if the database is empty, sign in and tap **Add sample
data** on the admin dashboard. It loads `assets/seed/sample_data.json`, turns
it into model objects and writes them to Firestore through the normal
services: Jumu'ah details, a 17-day timetable around today and seven
announcements.

### Checks

```bash
flutter analyze
flutter test
```

The tests replace Firebase with in-memory fake services
(`test/support/fake_services.dart`), so they run offline.

## Firebase setup (only for a new Firebase project)

1. In the [Firebase console](https://console.firebase.google.com), create a
   project.
2. **Authentication → Sign-in method → Email/Password → Enable.**
3. **Firestore Database → Create database** (production mode), then open
   **Rules**, paste the contents of [`firestore.rules`](firestore.rules) and
   publish.
4. Install the tools once:
   ```bash
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   ```
5. In the project folder, run `flutterfire configure --project=<project-id>`
   and select Android, iOS, macOS and Web. This replaces
   `lib/firebase_options.dart` and adds the platform configuration files.
6. `flutter run`, create an admin account, then tap **Add sample data**.

Without step 5 the app opens a screen that explains Firebase is not
configured, instead of crashing.

If `flutterfire configure` stops with `cannot load such file -- xcodeproj`,
the Ruby gem it uses to edit the Xcode project is missing. Run
`flutterfire configure --platforms=android,web` instead; the iOS / macOS
options can then be copied from `ios/Runner/GoogleService-Info.plist` into
`lib/firebase_options.dart` (as we did).

## Architecture

```
lib/
  main.dart            Firebase start-up, MultiProvider, routes
  firebase_options.dart  Firebase client configuration (from flutterfire)
  models/              Typed model classes with fromMap / toMap
  services/            All data access (Firebase Auth, Firestore, Shared Preferences)
  providers/           Provider ChangeNotifiers: shared app state
  screens/             One file per screen (+ AdminGate route guard)
  widgets/             Reusable widgets (cards, buttons, loading / error panels, ...)
  utils/               Colours, text styles, spacing, theme, routes, validators
assets/
  fonts/               Plus Jakarta Sans (SIL OFL 1.1)
  images/              Local (bundled) images
  seed/                Sample records that an admin can load into Firestore
firestore.rules        Security rules
test/                  Widget and unit tests with fake services
```

Data flows in one direction: **Firestore → service → provider → screen**.
Screens never call Firebase directly: they read model objects from providers
and call provider methods, which call the services. Every service is an
abstract class with a Firebase implementation, created in
`services/app_services.dart`; the tests pass in-memory fakes instead.

### Data source: AlAdhan REST API (adhan times)

`AladhanPrayerTimesApi` (`lib/services/prayer_times_api.dart`) calls
`GET https://api.aladhan.com/v1/calendar/{year}/{month}` with the Sabancı
University coordinates, `method=13` (Diyanet İşleri Başkanlığı) and
`timezonestring=Europe/Istanbul`, using the `http` package. It checks the
status code, times out after 10 seconds and turns network, status and
parsing failures into readable messages. Each day is parsed into an
`AdhanTimes` model (`fromJson` / `toJson`). No API key is needed.

`TimetableProvider` loads a month the first time a screen asks for one of
its days and merges the two sources:

| Firestore day | API day | What S1 and S2 show |
| --- | --- | --- |
| yes | yes | adhan from the API, iqamah from the masjid |
| yes | no (offline) | the masjid's timetable as published |
| no | yes | adhan from the API, estimated iqamah, with a note |
| no | no | the empty state |

When the API fails, S2 shows "Adhan times could not be updated" with
**Try again**; the rest of the app keeps working from Firestore.

### Data source: Cloud Firestore

| Collection / document | Model | Fields |
| --- | --- | --- |
| `announcements/{id}` | `Announcement` | `title`, `description`, `category` (general · jumuah · events · important), `publishedAt` (timestamp), `imageUrl`?, `eventTime`?, `location`?, `eventAt`? (timestamp, Events only), `authorId` (Firebase Auth user ID), `authorName`, `createdAt`, `updatedAt` |
| `timetable/{yyyy-MM-dd}` | `DaySchedule` + `PrayerSchedule` | `date`, `prayers` (list of `{prayer, adhan "HH:mm", iqamah "HH:mm"}`), `notes`?, `updatedBy` (user ID), `updatedAt` |
| `masjid/jumuah` | `JumuahInfo` | `khutbahTime`, `salahTime`, `locationName`, `locationNote`, `khutbahNote`, `notices` (list), `khutbahUrlTr`?, `khutbahUrlEn`?, `updatedBy` |
| `users/{uid}` | `AppUser` | `fullName`, `email`, `createdAt`, `updatedAt` |

Each model has a `fromMap` that never crashes on missing or wrongly typed
fields (it falls back to safe defaults or skips the bad entry) and a `toMap`
for saving.

**User-specific data:** each admin's profile is stored under their user ID,
and every announcement records the user ID of the admin who published it.
On the dashboard each admin sees and manages only their own announcements,
and the security rules only let that admin edit or delete them. Students
read everything without signing in.

### State management: Provider

| Provider | Holds | Used by |
| --- | --- | --- |
| `AuthProvider` | signed-in admin, sign in / sign up / sign out | Home (admin icon), S5, S6, S7, S8, S9, S10, S11, `AdminGate` |
| `ProfileProvider` | the signed-in admin's `users/{uid}` profile, update name | S11 |
| `TimetableProvider` | all timetable days merged with API adhan times, save / delete | S1, S2, S7, S9 |
| `AnnouncementProvider` | all announcements, filter, hidden IDs, create / update / delete | S1, S3, S3.1, S4, S7, S8 |
| `JumuahProvider` | this week's Jumu'ah details, save | S1, S4, S7, S10 |

Providers subscribe to Firestore streams, so a change made on one screen
appears on every other screen without a refresh. Each exposes a
`LoadStatus` (loading · ready · error); every data screen shows a loading
indicator, an empty message and an error message with **Try again**.
`setState` is used only for local UI state (form fields, the selected date
on S2, the dashboard section toggle).

### Which screens read or write which data

| Screen | Reads | Writes |
| --- | --- | --- |
| S1 Home | timetable, announcements, Jumu'ah, signed-in admin | – |
| S2 Prayer timetable | timetable | – |
| S3 Announcements | announcements | filter + hidden IDs (Shared Preferences) |
| S3.1 Announcement detail | announcements | hidden IDs (Shared Preferences) |
| Hidden announcements | announcements hidden on this device | hidden IDs (Shared Preferences): show one or all again |
| S4 Jumu'ah | Jumu'ah, announcements (Jumu'ah category) | hidden IDs (Shared Preferences) |
| S5 Admin sign in | – | Firebase Auth session, password reset email |
| S6 Create account | – | Firebase Auth account, `users/{uid}` |
| S7 Admin dashboard | own announcements, timetable, Jumu'ah | deletes announcements and days, sample data, sign out |
| S8 Announcement form | announcement being edited | creates / updates `announcements`, with event date, time and location for Events |
| S9 Timetable form | day being edited, existing dates | creates / updates / moves `timetable` days |
| S10 Jumu'ah form | Jumu'ah details being edited | creates / updates `masjid/jumuah` (with `updatedBy` user ID and optional khutbah links) |
| S11 Profile | `users/{uid}` | updates `users/{uid}` and the Firebase Auth display name |

### Persistence and offline support

| Data | Stored with | Without a connection |
| --- | --- | --- |
| Announcements, timetable, Jumu'ah, profile | Firestore offline persistence (on by default on Android and iOS) | the last loaded data is shown |
| Adhan times of this month and the next | Shared Preferences (JSON), `SharedPreferencesAdhanCache` | S2 shows the saved times and when they were saved |
| Unfinished announcement (S8) | Shared Preferences, one key per user ID | restored when the same admin opens the form again |
| Filter, hidden announcements, last update time | Shared Preferences | restored |

- **Out-of-date data:** `ConnectionProvider` reads the Firestore snapshot
  metadata. After 3 seconds without the server a banner shows the time of the
  last update.
- **Refresh:** Firestore streams update by themselves when the connection is
  back, and `TimetableProvider` loads the failed adhan months again.
- **Offline writes:** Firestore keeps the change and sends it later. After
  8 seconds the form closes and says so.
- **Different users:** profiles and drafts are stored per user ID. The other
  cached data is public and can be read without signing in.
- **Broken saved data** is ignored and the default is used. Passwords are
  never stored by the app.

### Settings saved with Shared Preferences

- `announcement_filter` – the category chip selected on S3 (restored on reopen)
- `hidden_announcement_ids` – announcements a student hid on S3, S3.1 or S4
- `last_updated` – when the data was last confirmed by the server
- `announcement_draft_<uid>` – the unfinished announcement of one admin
- `adhan_times_<year>-<month>` – saved adhan times

## Release build

```bash
flutter build apk --release
```

The APK is created at `build/app/outputs/flutter-apk/app-release.apk` and
published under [Releases](https://github.com/CodeAlamin2024/SUmmah-cs310/releases).
It is signed with the default debug key.

## Known limitations

- On the web, Firestore data is not kept after the page is closed.
- The offline banner can take a few seconds to appear, because Firestore
  first tries to reconnect.
- A change made offline that the security rules reject is undone when the
  connection is back, without a message.
- Sample data can only be added with a connection.

## Screens

| ID | Screen | File |
|----|--------|------|
| S1 | Home dashboard | `screens/home_screen.dart` |
| S2 | Prayer timetable | `screens/timetable_screen.dart` |
| S3 | Announcements | `screens/announcements_screen.dart` |
| S3.1 | Announcement detail | `screens/announcement_detail_screen.dart` |
| S4 | Jumu'ah | `screens/jumuah_screen.dart` |
| S5 | Admin sign in | `screens/admin_sign_in_screen.dart` |
| S6 | Create account | `screens/create_account_screen.dart` |
| S7 | Admin dashboard | `screens/admin_dashboard_screen.dart` |
| S8 | Announcement form | `screens/announcement_form_screen.dart` |
| S9 | Timetable form | `screens/timetable_form_screen.dart` |
| S10 | Jumu'ah form | `screens/jumuah_form_screen.dart` |
| S11 | Profile | `screens/profile_screen.dart` |

## Step 3 requirement checklist

- **Models and JSON parsing:** `lib/models/` with `fromMap` / `toMap`; missing or null fields never crash; screens use model objects only; no placeholder data left in widgets (sample records live in Firestore, loaded from `assets/seed/`)
- **Data source and CRUD:** announcements are created (S8), read (S1, S3, S3.1, S4, S7), updated (S8) and deleted (S7); timetable days are created, updated, moved and deleted (S7, S9); all changes persist in Firestore
- **Errors:** Firestore and Auth errors and slow requests (8–20 s timeouts) become readable messages; nothing crashes
- **Shared Preferences:** selected filter and hidden announcements restored on reopen
- **Authentication:** sign up, sign in and sign out with Firebase Auth; clear messages for wrong password, email in use, weak password, invalid email, too many attempts and no connection; `AdminGate` keeps signed-out users out of S7–S9; sessions survive a restart
- **State management:** Provider for all shared state; loading, empty and error states on every data screen; SnackBars after saves, deletes, hiding and sign-out
- **Code organisation:** data access only in `lib/services/`; widgets never call Firebase or HTTP
