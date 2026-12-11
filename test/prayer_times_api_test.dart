import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:summah/models/adhan_times.dart';
import 'package:summah/models/prayer_schedule.dart';
import 'package:summah/providers/timetable_provider.dart';
import 'package:summah/services/prayer_times_api.dart';
import 'package:summah/services/service_exception.dart';

import 'support/fake_services.dart';

Map<String, dynamic> _apiDay(String date, List<String> times) => {
  'timings': {
    'Fajr': '${times[0]} (+03)',
    'Sunrise': '08:00 (+03)',
    'Dhuhr': '${times[1]} (+03)',
    'Asr': '${times[2]} (+03)',
    'Maghrib': '${times[3]} (+03)',
    'Isha': '${times[4]} (+03)',
  },
  'date': {
    'gregorian': {'date': date},
  },
};

AdhanTimes _adhan(String date, List<String> times) =>
    AdhanTimes.fromJson(_apiDay(date, times))!;

DaySchedule _published(String key) => DaySchedule.fromMap(key, {
  'date': key,
  'prayers': [
    {'prayer': 'fajr', 'adhan': '06:30', 'iqamah': '06:50'},
    {'prayer': 'dhuhr', 'adhan': '12:50', 'iqamah': '13:05'},
    {'prayer': 'asr', 'adhan': '15:10', 'iqamah': '15:25'},
    {'prayer': 'maghrib', 'adhan': '17:35', 'iqamah': '17:42'},
    {'prayer': 'isha', 'adhan': '19:00', 'iqamah': '19:15'},
  ],
})!;

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('AdhanTimes', () {
    test('reads the AlAdhan timings and skips incomplete days', () {
      final day = _adhan('14-12-2026', [
        '06:41',
        '12:59',
        '15:16',
        '17:37',
        '19:03',
      ]);
      expect(day.date, DateTime.utc(2026, 12, 14));
      expect(day.adhanFor(Prayer.fajr), DateTime.utc(2026, 12, 14, 6, 41));
      expect(day.adhanFor(Prayer.isha), DateTime.utc(2026, 12, 14, 19, 3));

      expect(AdhanTimes.fromJson({'timings': {}}), isNull);
      expect(AdhanTimes.fromJson(null), isNull);
    });

    test('toJson and fromJson round-trip', () {
      final day = _adhan('01-12-2026', [
        '06:30',
        '12:55',
        '15:20',
        '17:38',
        '19:04',
      ]);
      final copy = AdhanTimes.fromJson(day.toJson())!;
      expect(copy.date, day.date);
      expect(copy.minutes, day.minutes);
    });
  });

  group('AladhanPrayerTimesApi', () {
    test('requests the Diyanet method and parses the month', () async {
      late Uri requested;
      final api = AladhanPrayerTimesApi(
        client: MockClient((request) async {
          requested = request.url;
          return http.Response(
            jsonEncode({
              'code': 200,
              'data': [
                _apiDay('01-12-2026', ['06:30', '12:55', '15:20', '17:38', '19:04']),
                _apiDay('02-12-2026', ['06:31', '12:55', '15:19', '17:38', '19:04']),
                {'timings': 'broken'},
              ],
            }),
            200,
          );
        }),
      );

      final days = await api.fetchMonth(2026, 12);

      expect(requested.host, 'api.aladhan.com');
      expect(requested.path, '/v1/calendar/2026/12');
      expect(requested.queryParameters['method'], '13');
      expect(days, hasLength(2));
      expect(days.last.adhanFor(Prayer.fajr), DateTime.utc(2026, 12, 2, 6, 31));
    });

    test('turns a failed status code into a ServiceException', () async {
      final api = AladhanPrayerTimesApi(
        client: MockClient((_) async => http.Response('oops', 500)),
      );
      await expectLater(
        api.fetchMonth(2026, 12),
        throwsA(
          isA<ServiceException>().having(
            (e) => e.message,
            'message',
            contains('500'),
          ),
        ),
      );
    });

    test('turns a network failure into a ServiceException', () async {
      final api = AladhanPrayerTimesApi(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      await expectLater(
        api.fetchMonth(2026, 12),
        throwsA(isA<ServiceException>()),
      );
    });

    test('turns an unreadable body into a ServiceException', () async {
      final api = AladhanPrayerTimesApi(
        client: MockClient((_) async => http.Response('<html>', 200)),
      );
      await expectLater(
        api.fetchMonth(2026, 12),
        throwsA(isA<ServiceException>()),
      );
    });
  });

  group('TimetableProvider with the API', () {
    late FakeTimetableService timetable;
    late FakePrayerTimesApi api;

    setUp(() {
      timetable = FakeTimetableService();
      api = FakePrayerTimesApi();
      final published = _published('2026-12-14');
      timetable.days[published.dateKey] = published;
      api.addDay(_adhan('14-12-2026', ['06:41', '12:59', '15:16', '17:37', '19:03']));
      api.addDay(_adhan('15-12-2026', ['06:42', '12:59', '15:16', '17:37', '19:03']));
    });

    test('uses API adhan and masjid iqamah for a published day', () async {
      final provider = TimetableProvider(timetable, prayerTimes: api);
      await _settle();
      provider.dayFor(DateTime.utc(2026, 12, 14));
      await _settle();

      final fajr = provider.dayFor(DateTime.utc(2026, 12, 14))!.prayers.first;
      expect(fajr.adhanTime, DateTime.utc(2026, 12, 14, 6, 41));
      expect(fajr.iqamahTime, DateTime.utc(2026, 12, 14, 6, 50));
      expect(provider.usesApiAdhan(DateTime.utc(2026, 12, 14)), isTrue);
      expect(api.requests, ['2026-12']);
      provider.dispose();
    });

    test('estimates iqamah for a day the masjid has not published', () async {
      final provider = TimetableProvider(timetable, prayerTimes: api);
      await _settle();
      provider.dayFor(DateTime.utc(2026, 12, 15));
      await _settle();

      final day = provider.dayFor(DateTime.utc(2026, 12, 15))!;
      expect(day.prayers, hasLength(5));
      expect(day.prayers.first.adhanTime, DateTime.utc(2026, 12, 15, 6, 42));
      expect(day.prayers.first.iqamahTime, DateTime.utc(2026, 12, 15, 7, 2));
      expect(day.notes, TimetableProvider.estimatedNote);
      provider.dispose();
    });

    test('falls back to the masjid timetable when the API fails', () async {
      api.error = const ServiceException('Could not reach the service.');
      final provider = TimetableProvider(timetable, prayerTimes: api);
      await _settle();
      provider.dayFor(DateTime.utc(2026, 12, 14));
      await _settle();

      expect(provider.adhanError, 'Could not reach the service.');
      final fajr = provider.dayFor(DateTime.utc(2026, 12, 14))!.prayers.first;
      expect(fajr.adhanTime, DateTime.utc(2026, 12, 14, 6, 30));
      expect(provider.dayFor(DateTime.utc(2026, 12, 15)), isNull);
      expect(api.requests, ['2026-12']);

      api.error = null;
      provider.retryAdhan();
      provider.dayFor(DateTime.utc(2026, 12, 14));
      await _settle();

      expect(provider.adhanError, isNull);
      expect(provider.usesApiAdhan(DateTime.utc(2026, 12, 14)), isTrue);
      expect(api.requests, ['2026-12', '2026-12']);
      provider.dispose();
    });
  });
}
