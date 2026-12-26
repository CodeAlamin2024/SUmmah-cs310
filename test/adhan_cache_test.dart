import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:summah/main.dart';
import 'package:summah/models/adhan_times.dart';
import 'package:summah/models/prayer_schedule.dart';
import 'package:summah/providers/timetable_provider.dart';
import 'package:summah/screens/main_shell.dart';
import 'package:summah/services/adhan_cache_service.dart';
import 'package:summah/services/prayer_service.dart';
import 'package:summah/services/service_exception.dart';

import 'support/fake_services.dart';

AdhanTimes _day(DateTime date) => AdhanTimes(
  date: PrayerService.dateOnly(date),
  minutes: const {
    Prayer.fajr: 400,
    Prayer.dhuhr: 780,
    Prayer.asr: 920,
    Prayer.maghrib: 1060,
    Prayer.isha: 1150,
  },
);

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('SharedPreferencesAdhanCache', () {
    final now = DateTime.now();

    test('a saved month is still there when the app is opened again', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await SharedPreferencesAdhanCache().saveMonth(now.year, now.month, [
        _day(now),
      ]);

      final saved = await SharedPreferencesAdhanCache().loadMonth(
        now.year,
        now.month,
      );

      expect(saved!.days, hasLength(1));
      expect(saved.days.first.date, PrayerService.dateOnly(now));
      expect(saved.days.first.minutes, _day(now).minutes);
    });

    test('a missing or broken month gives null instead of an error', () async {
      final key = SharedPreferencesAdhanCache.keyFor(now.year, now.month);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({key: '{broken'});
      final cache = SharedPreferencesAdhanCache();

      expect(await cache.loadMonth(now.year, now.month), isNull);
      expect(await cache.loadMonth(2020, 1), isNull);
    });

    test('old months are removed when a new month is saved', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            SharedPreferencesAdhanCache.keyFor(2020, 1): '{}',
            'announcement_filter': 'events',
          });
      await SharedPreferencesAdhanCache().saveMonth(now.year, now.month, [
        _day(now),
      ]);

      expect(await SharedPreferencesAsync().getKeys(), {
        SharedPreferencesAdhanCache.keyFor(now.year, now.month),
        'announcement_filter',
      });
    });
  });

  test('TimetableProvider shows the saved month when the API fails', () async {
    final date = DateTime.utc(2026, 12, 28);
    final api = FakePrayerTimesApi()..addDay(_day(date));
    final cache = InMemoryAdhanCache();

    final online = TimetableProvider(
      FakeTimetableService(),
      prayerTimes: api,
      adhanCache: cache,
    );
    online.dayFor(date);
    await _settle();
    expect(online.adhanSavedAt(date), isNull);
    online.dispose();

    api.error = const ServiceException('Could not reach the service.');
    final offline = TimetableProvider(
      FakeTimetableService(),
      prayerTimes: api,
      adhanCache: cache,
    );
    offline.dayFor(date);
    await _settle();

    expect(offline.dayFor(date)!.prayers, hasLength(5));
    expect(offline.adhanSavedAt(date), isNotNull);
    expect(offline.adhanError, 'Could not reach the service.');
    offline.dispose();
  });

  test('failed months load again when the connection is back', () async {
    final date = DateTime.utc(2026, 12, 28);
    final api = FakePrayerTimesApi()
      ..addDay(_day(date))
      ..error = const ServiceException('No connection.');
    final provider = TimetableProvider(
      FakeTimetableService(),
      prayerTimes: api,
    );
    provider.updateConnection(offline: true);
    provider.dayFor(date);
    await _settle();
    expect(provider.dayFor(date), isNull);

    api.error = null;
    provider.updateConnection(offline: false);
    await _settle();

    expect(provider.adhanError, isNull);
    expect(provider.dayFor(date)!.prayers, hasLength(5));
    expect(api.requests, ['2026-12', '2026-12']);
    provider.dispose();
  });

  testWidgets('S2 says when the shown adhan times were saved', (tester) async {
    final today = PrayerService.todayInTurkey();
    final services = TestServices();
    services.prayerTimes.error = const ServiceException('No connection.');
    services.adhanCache.months['${today.year}-${today.month}'] =
        SavedAdhanMonth(
          days: [_day(today)],
          savedAt: DateTime(2026, 12, 1, 9, 5),
        );

    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: const MainShell(initialIndex: MainShell.timetableTab),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('06:40'), findsWidgets);
    expect(
      find.text('Showing the times saved on 1 Dec 2026, 09:05.'),
      findsOneWidget,
    );
  });
}
