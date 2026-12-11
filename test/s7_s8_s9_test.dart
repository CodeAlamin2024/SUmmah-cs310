import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/models/announcement.dart';
import 'package:summah/models/app_user.dart';
import 'package:summah/models/prayer_schedule.dart';
import 'package:summah/screens/admin_dashboard_screen.dart';
import 'package:summah/screens/admin_gate.dart';
import 'package:summah/screens/announcement_form_screen.dart';
import 'package:summah/screens/timetable_form_screen.dart';
import 'package:summah/services/prayer_service.dart';
import 'package:summah/utils/date_format.dart';

import 'support/fake_services.dart';

/// A fixed Monday so the form tests always show the same dates.
final DateTime _monday = DateTime.utc(2026, 11, 16);

const _dashboard = AdminGate(child: AdminDashboardScreen());

/// A first screen with an "Open" button that pushes [screen], so the
/// screen can close itself after saving.
Widget _launcher(Widget screen) {
  return Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<bool>(builder: (_) => screen)),
          child: const Text('Open'),
        ),
      ),
    ),
  );
}

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded(signedIn: true));

  testWidgets('S7 shows the admin their own announcements and the timetable', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    expect(find.text('Admin dashboard'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('${services.announcements.items.length}'), findsOneWidget);
    expect(find.text('${services.timetable.days.length}'), findsOneWidget);
    expect(
      find.text(services.announcements.snapshot.first.title),
      findsOneWidget,
    );
    expect(find.text('New announcement'), findsOneWidget);

    await tester.tap(find.text('Timetable'));
    await tester.pumpAndSettle();

    final today = PrayerService.todayInTurkey();
    final days = services.timetable.snapshot;
    expect(find.text(DateFormatter.weekdayShort(today)), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Add day'), findsOneWidget);
    expect(
      find.text(
        'Timetable published for '
        '${DateFormatter.range(days.first.date, days.last.date)}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('S7 shows another admin only their own (empty) announcements', (
    tester,
  ) async {
    const other = AppUser(uid: 'uid-other', email: 'other@summah.test');
    services.auth.signInAs(other);
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    expect(find.text('0'), findsOneWidget);
    expect(
      find.textContaining('You have not published any announcements'),
      findsOneWidget,
    );
    expect(find.text('Add sample data'), findsOneWidget);
  });

  testWidgets('S7 deletes an announcement from the data source after D3', (
    tester,
  ) async {
    final first = services.announcements.snapshot.first;
    final countBefore = services.announcements.items.length;
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Delete announcement').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete announcement?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text(first.title), findsNothing);
    expect(find.text('${countBefore - 1}'), findsOneWidget);
    expect(find.text('Announcement deleted'), findsOneWidget);
    expect(services.announcements.items.any((a) => a.id == first.id), isFalse);
  });

  testWidgets('S7 adds and deletes a timetable day', (tester) async {
    final countBefore = services.timetable.days.length;
    final firstDay = services.timetable.snapshot.first.date;
    final newDay = services.timetable.snapshot.last.date.add(
      const Duration(days: 1),
    );
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    await tester.tap(find.text('Timetable'));
    await tester.pumpAndSettle();

    // "Add day" opens S9 on the first date without a timetable.
    await tester.tap(find.text('Add day'));
    await tester.pumpAndSettle();
    expect(find.text('Add timetable'), findsWidgets);

    final addButton = find.widgetWithText(FilledButton, 'Add timetable');
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(
      find.text('Save timetable for ${DateFormatter.short(newDay)}?'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('${countBefore + 1}'), findsOneWidget);
    expect(find.text('Timetable added'), findsOneWidget);
    expect(services.timetable.dayFor(newDay)?.updatedBy, testAdmin.uid);

    final deleteFirst = find.byTooltip(
      'Delete timetable for ${DateFormatter.short(firstDay)}',
    );
    await tester.ensureVisible(deleteFirst);
    await tester.tap(deleteFirst);
    await tester.pumpAndSettle();
    expect(find.text('Delete timetable?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('$countBefore'), findsOneWidget);
    expect(find.text('Timetable deleted'), findsOneWidget);
    expect(services.timetable.dayFor(firstDay), isNull);
  });

  testWidgets('Sign out returns to S5 and the dashboard stays protected', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(services.auth.currentUser, isNull);
    expect(find.text('Admin sign in'), findsOneWidget);
    expect(find.text('Signed out'), findsOneWidget);

    // Going back shows the protected route's gate, not the dashboard.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Admin dashboard'), findsNothing);
    expect(find.text('Admin sign in'), findsOneWidget);
  });

  testWidgets('S8 shows inline validation errors when submitted empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AnnouncementFormScreen()),
    );

    final publishButton = find.widgetWithText(FilledButton, 'Publish');
    await tester.ensureVisible(publishButton);
    await tester.tap(publishButton);
    await tester.pump();

    expect(find.text('Enter a title'), findsOneWidget);
    expect(find.text('Write at least 20 characters'), findsOneWidget);
    // The dropdown hint and its error message.
    expect(find.text('Choose a category'), findsNWidgets(2));
  });

  testWidgets('S8 publishes from S7 and the announcement reaches the feed', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    await tester.tap(find.text('New announcement'));
    await tester.pumpAndSettle();

    const title = 'Ramadan preparation meeting';
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), title);
    await tester.enterText(
      fields.at(1),
      'Join us after Maghrib to coordinate volunteers for the upcoming month.',
    );

    await tester.tap(
      find.byType(DropdownButtonFormField<AnnouncementCategory>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Events').last);
    await tester.pumpAndSettle();

    final eventPicker = find.text('Choose date and time');
    await tester.ensureVisible(eventPicker);
    await tester.tap(eventPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Masjid study room',
    );

    final publishButton = find.widgetWithText(FilledButton, 'Publish');
    await tester.ensureVisible(publishButton);
    await tester.tap(publishButton);
    await tester.pumpAndSettle();

    // D2 confirmation dialog.
    expect(find.text('Publish announcement?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Publish'));
    await tester.pumpAndSettle();

    expect(find.text('Announcement published'), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    final saved = services.announcements.items.firstWhere(
      (a) => a.title == title,
    );
    expect(saved.category, AnnouncementCategory.events);
    expect(saved.authorId, testAdmin.uid);
  });

  testWidgets('S9 shows an inline error when iqamah is before adhan', (
    tester,
  ) async {
    final seeded = await tester.runAsync(
      () => TestServices.seeded(today: _monday),
    );
    final day = seeded!.timetable.dayFor(_monday)!;
    final prayers = List<PrayerSchedule>.from(day.prayers);
    prayers[2] = prayers[2].copyWith(
      adhanTime: DateTime.utc(2026, 11, 16, 15, 26),
      iqamahTime: DateTime.utc(2026, 11, 16, 15, 20),
    );

    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: TimetableFormScreen(schedule: day.copyWith(prayers: prayers)),
      ),
    );

    final saveButton = find.widgetWithText(FilledButton, 'Save changes');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Iqamah must be after adhan (15:26)'), findsOneWidget);
  });

  testWidgets('S9 shows an inline error for a duplicate date', (tester) async {
    final seeded = await tester.runAsync(
      () => TestServices.seeded(today: _monday),
    );
    final day = seeded!.timetable.dayFor(_monday)!;

    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: TimetableFormScreen(schedule: day, existingDates: [day.date]),
      ),
    );

    final saveButton = find.widgetWithText(FilledButton, 'Save changes');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('A timetable for 16 Nov already exists'), findsOneWidget);

    // The date field opens the date picker.
    await tester.tap(find.byKey(const Key('timetable_date_picker')));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarDatePicker), findsOneWidget);
  });

  testWidgets('S9 saves a valid day to the data source after D4', (
    tester,
  ) async {
    final seeded = await tester.runAsync(
      () => TestServices.seeded(today: _monday),
    );
    final day = seeded!.timetable.dayFor(_monday)!;

    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: _launcher(TimetableFormScreen(schedule: day)),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final saveButton = find.widgetWithText(FilledButton, 'Save changes');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Save timetable for 16 Nov?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    final saved = services.timetable.dayFor(_monday)!;
    expect(saved.updatedBy, testAdmin.uid);
    expect(saved.prayers.length, 5);
    // The form closed itself after saving.
    expect(find.text('Open'), findsOneWidget);
  });
}
