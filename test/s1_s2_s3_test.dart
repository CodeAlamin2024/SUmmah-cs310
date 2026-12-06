import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/models/announcement.dart';
import 'package:summah/models/jumuah_info.dart';
import 'package:summah/models/prayer_schedule.dart';
import 'package:summah/services/prayer_service.dart';
import 'package:summah/services/service_exception.dart';

import 'support/fake_services.dart';

Finder _navTab(String label) =>
    find.widgetWithText(NavigationDestination, label);

void main() {
  group('Models', () {
    test('Announcement.fromMap fills safe defaults for missing fields', () {
      final announcement = Announcement.fromMap('x1', {'category': 'unknown'});
      expect(announcement.id, 'x1');
      expect(announcement.title, 'Untitled announcement');
      expect(announcement.description, '');
      expect(announcement.category, AnnouncementCategory.general);
      expect(announcement.imageUrl, isNull);
      expect(Announcement.fromMap('x2', null).title, 'Untitled announcement');
    });

    test('Announcement survives a toMap / fromMap round trip', () {
      final original = Announcement(
        id: 'a1',
        title: 'Halaqa',
        description: 'Weekly study circle after Maghrib.',
        category: AnnouncementCategory.events,
        publishedAt: DateTime(2026, 12, 1, 9),
        location: 'Study room',
        authorId: 'uid-1',
      );
      final map = original.toMap();
      expect(map['publishedAt'], isA<Timestamp>());

      final copy = Announcement.fromMap('a1', map);
      expect(copy.title, original.title);
      expect(copy.category, AnnouncementCategory.events);
      expect(copy.publishedAt, original.publishedAt);
      expect(copy.location, 'Study room');
      expect(copy.authorId, 'uid-1');
    });

    test('DaySchedule.fromMap skips bad prayers and rejects bad dates', () {
      final day = DaySchedule.fromMap('2026-12-04', {
        'prayers': [
          {'prayer': 'isha', 'adhan': '19:05', 'iqamah': '19:25'},
          {'prayer': 'fajr', 'adhan': '06:30', 'iqamah': '06:50'},
          {'prayer': 'asr', 'adhan': 'later', 'iqamah': '15:40'},
          'not a map',
        ],
      })!;
      expect(day.date, DateTime.utc(2026, 12, 4));
      expect(day.prayers.map((p) => p.prayer), [Prayer.fajr, Prayer.isha]);
      expect(day.prayers.first.iqamahTime, DateTime.utc(2026, 12, 4, 6, 50));
      expect(day.notes, isNull);
      expect(day.toMap()['date'], '2026-12-04');

      expect(DaySchedule.fromMap('not-a-date', {}), isNull);
    });

    test('JumuahInfo.fromMap uses placeholders for missing fields', () {
      final info = JumuahInfo.fromMap({
        'khutbahTime': '13:00',
        'notices': ['Arrive early', 42, ''],
      });
      expect(info.khutbahTime, '13:00');
      expect(info.salahTime, '--:--');
      expect(info.notices, ['Arrive early']);
    });
  });

  group('PrayerService', () {
    late TestServices services;
    final thursday = DateTime.utc(2026, 11, 19);

    setUp(() async => services = await TestServices.seeded(today: thursday));

    test('finds the next prayer during the day', () {
      final now = DateTime.utc(2026, 11, 19, 12, 0);
      final status = PrayerService.status(services.timetable.dayFor, now)!;
      expect(status.next.prayer, Prayer.dhuhr);
      expect(status.next.type, PrayerEventType.adhan);
      expect(status.isTomorrow, isFalse);
      expect(status.progress, inInclusiveRange(0, 1));
    });

    test("moves on to tomorrow's Fajr after Isha", () {
      final now = DateTime.utc(2026, 11, 19, 23, 0);
      final status = PrayerService.status(services.timetable.dayFor, now)!;
      expect(status.next.prayer, Prayer.fajr);
      expect(status.isTomorrow, isTrue);
      expect(PrayerService.highlightedPrayer(status, now), isNull);
    });

    test("Friday Dhuhr iqamah matches the Jumu'ah salah time", () {
      final friday = services.timetable.dayFor(DateTime.utc(2026, 11, 20))!;
      final dhuhr = friday.prayers.firstWhere((p) => p.prayer == Prayer.dhuhr);
      expect(dhuhr.iqamahTime.hour, 13);
      expect(dhuhr.iqamahTime.minute, 20);
      expect(friday.notes, contains("Jumu'ah"));
    });

    test('nextFriday returns today on Fridays', () {
      expect(PrayerService.nextFriday(thursday), DateTime.utc(2026, 11, 20));
      expect(
        PrayerService.nextFriday(DateTime.utc(2026, 11, 20)),
        DateTime.utc(2026, 11, 20),
      );
    });
  });

  group('Student screens', () {
    late TestServices services;

    setUp(() async => services = await TestServices.seeded());

    testWidgets("S1 shows the countdown, today's prayers and opens S2", (
      tester,
    ) async {
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();

      expect(find.textContaining('Next prayer'), findsOneWidget);
      expect(find.text("Today's prayers"), findsOneWidget);
      for (final prayer in Prayer.values) {
        expect(find.text(prayer.label), findsWidgets);
      }

      await tester.ensureVisible(find.text('Full timetable'));
      await tester.tap(find.text('Full timetable'));
      await tester.pump();
      expect(find.text('Prayer timetable'), findsOneWidget);
    });

    testWidgets('S1 shows a loading indicator until the data arrives', (
      tester,
    ) async {
      services.timetable.neverLoads = true;
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();

      expect(find.text('Loading prayer times…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
    });

    testWidgets('S3 shows an error with Try again when loading fails', (
      tester,
    ) async {
      services.announcements.loadError = const ServiceException(
        'The database cannot be reached right now.',
      );
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();
      await tester.tap(_navTab('Announcements'));
      await tester.pump();

      expect(find.text('Could not load announcements'), findsOneWidget);
      expect(
        find.text('The database cannot be reached right now.'),
        findsOneWidget,
      );

      services.announcements.loadError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Thursday halaqa after Maghrib'), findsOneWidget);
    });

    testWidgets(
      'S2 moves between days and shows an empty state when no times exist',
      (tester) async {
        await tester.pumpWidget(SummahApp(services: services.app));
        await tester.pump();
        await tester.tap(_navTab('Timetable'));
        await tester.pump();
        expect(find.text('Today'), findsOneWidget);

        await tester.tap(find.byTooltip('Next day'));
        await tester.pump();
        expect(find.text('Not today'), findsOneWidget);
        expect(find.text('Back to today'), findsOneWidget);

        // Sample times are published 13 days ahead; the 14th day has none.
        for (var i = 0; i < 13; i++) {
          await tester.tap(find.byTooltip('Next day'));
          await tester.pump();
        }
        expect(find.text('No timetable for this date'), findsOneWidget);

        await tester.ensureVisible(find.text('Back to today'));
        await tester.tap(find.text('Back to today'));
        await tester.pump();
        expect(find.text('Today'), findsOneWidget);
      },
    );

    testWidgets('S3 filters by category and saves the filter on the device', (
      tester,
    ) async {
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();
      await tester.tap(_navTab('Announcements'));
      await tester.pump();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Events'));
      await tester.pump();

      expect(find.text('Thursday halaqa after Maghrib'), findsOneWidget);
      expect(find.text('Volunteers needed for masjid cleaning'), findsNothing);
      expect(services.preferences.filter, 'events');
    });

    testWidgets('S3 restores the saved filter when the app is reopened', (
      tester,
    ) async {
      services.preferences.filter = 'jumuah';
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();
      await tester.tap(_navTab('Announcements'));
      await tester.pump();

      expect(find.text("Arrive early for Jumu'ah"), findsOneWidget);
      expect(find.text('Thursday halaqa after Maghrib'), findsNothing);
    });

    testWidgets(
      'S3 hides an announcement on the device and Undo brings it back',
      (tester) async {
        await tester.pumpWidget(SummahApp(services: services.app));
        await tester.pump();
        await tester.tap(_navTab('Announcements'));
        await tester.pump();

        final first = services.announcements.snapshot.first;
        expect(find.text(first.title), findsWidgets);

        await tester.tap(find.byTooltip('Hide announcement').first);
        await tester.pumpAndSettle();
        expect(find.text(first.title), findsNothing);
        expect(services.preferences.hiddenIds, [first.id]);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.text(first.title), findsWidgets);
        expect(services.preferences.hiddenIds, isEmpty);
      },
    );

    testWidgets('S3.1 opens from S3 with the event details', (tester) async {
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();
      await tester.tap(_navTab('Announcements'));
      await tester.pump();

      const title = 'Thursday halaqa after Maghrib';
      await tester.ensureVisible(find.text(title));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      expect(find.text('Announcement'), findsOneWidget);
      expect(find.text('Thursdays after Maghrib'), findsOneWidget);
      expect(find.text('Masjid study room'), findsOneWidget);
    });

    testWidgets('S4 "All Friday updates" opens S3 filtered to Jumu\'ah', (
      tester,
    ) async {
      await tester.pumpWidget(SummahApp(services: services.app));
      await tester.pump();
      await tester.tap(_navTab("Jumu'ah"));
      await tester.pump();

      await tester.ensureVisible(find.text('All Friday updates'));
      await tester.tap(find.text('All Friday updates'));
      await tester.pump();

      expect(find.text("Arrive early for Jumu'ah"), findsOneWidget);
      expect(find.text('Thursday halaqa after Maghrib'), findsNothing);
    });
  });
}
