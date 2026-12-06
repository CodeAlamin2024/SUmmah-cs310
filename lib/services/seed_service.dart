import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/announcement.dart';
import '../models/app_user.dart';
import '../models/jumuah_info.dart';
import '../models/model_parsing.dart';
import '../models/prayer_schedule.dart';
import 'announcement_service.dart';
import 'masjid_service.dart';
import 'service_exception.dart';
import 'timetable_service.dart';

/// How many records [SeedService.addSampleData] wrote.
class SeedResult {
  const SeedResult({required this.days, required this.announcements});

  final int days;
  final int announcements;
}

/// Fills an empty Firebase project with sample records, so the app has
/// something to show on first run (the brief allows demo data, as long as
/// it goes through the data source).
///
/// The records are read from `assets/seed/sample_data.json`, parsed into
/// model objects and written with the normal services, exactly like data an
/// admin enters by hand. The timetable is generated around [today], so the
/// countdown on Home always has current times.
class SeedService {
  SeedService({
    required this.announcements,
    required this.timetable,
    required this.masjid,
    AssetBundle? bundle,
  }) : _bundle = bundle ?? rootBundle;

  final AnnouncementService announcements;
  final TimetableService timetable;
  final MasjidService masjid;
  final AssetBundle _bundle;

  static const String assetPath = 'assets/seed/sample_data.json';

  /// Writes the sample Jumu'ah details, timetable and announcements as
  /// [author]. Announcements whose title is in [existingTitles] are skipped,
  /// so running it twice does not create duplicates.
  Future<SeedResult> addSampleData({
    required AppUser author,
    required DateTime today,
    Set<String> existingTitles = const {},
  }) async {
    final Map<String, dynamic> json;
    try {
      json = ModelParsing.map(jsonDecode(await _bundle.loadString(assetPath)));
    } on Object {
      throw const ServiceException('The sample data file could not be read.');
    }

    final jumuah = JumuahInfo.fromMap(
      ModelParsing.map(json['jumuah']),
    ).copyWith(updatedBy: author.uid);
    await masjid.saveJumuah(jumuah);

    final days = _days(ModelParsing.map(json['timetable']), today, author.uid);
    for (final day in days) {
      await timetable.saveDay(day);
    }

    var added = 0;
    for (final entry in ModelParsing.mapList(json['announcements'])) {
      final announcement = _announcement(entry, today, author);
      if (existingTitles.contains(announcement.title)) continue;
      await announcements.create(announcement);
      added++;
    }

    return SeedResult(days: days.length, announcements: added);
  }

  static Announcement _announcement(
    Map<String, dynamic> entry,
    DateTime today,
    AppUser author,
  ) {
    final daysAgo = entry['daysAgo'] is int ? entry['daysAgo'] as int : 0;
    // 09:00 local time on that day.
    final published = DateTime(today.year, today.month, today.day - daysAgo, 9);
    return Announcement.fromMap('', {
      ...entry,
      'publishedAt': published,
      'authorId': author.uid,
      'authorName': author.displayName,
    });
  }

  /// Builds the days from [daysBefore] days ago to [daysAfter] days ahead of
  /// [today]. Each prayer's adhan moves a little each day, the iqamah
  /// follows it (rounded up to five minutes), and on Fridays the Dhuhr
  /// iqamah is the Jumu'ah salah.
  static List<DaySchedule> _days(
    Map<String, dynamic> template,
    DateTime today,
    String uid,
  ) {
    final before = template['daysBefore'] is int
        ? template['daysBefore'] as int
        : 3;
    final after = template['daysAfter'] is int
        ? template['daysAfter'] as int
        : 13;
    final friday = ModelParsing.map(template['friday']);
    final fridayIqamah = ModelParsing.minutesOfDay(friday['dhuhrIqamah']);
    final fridayNotes = ModelParsing.optionalString(friday['notes']);
    final base = DateTime.utc(today.year, today.month, today.day);

    return [
      for (var offset = -before; offset <= after; offset++)
        _day(
          base.add(Duration(days: offset)),
          offset,
          ModelParsing.mapList(template['prayers']),
          fridayIqamah,
          fridayNotes,
          uid,
        ),
    ];
  }

  static DaySchedule _day(
    DateTime date,
    int offset,
    List<Map<String, dynamic>> prayers,
    int? fridayIqamah,
    String? fridayNotes,
    String uid,
  ) {
    final isFriday = date.weekday == DateTime.friday;
    final entries = <Map<String, dynamic>>[];
    for (final prayer in prayers) {
      final start = ModelParsing.minutesOfDay(prayer['adhan']);
      if (start == null) continue;
      final change = prayer['dailyChangeMinutes'];
      final gap = prayer['iqamahAfterMinutes'];
      final adhan = start + ((change is num ? change : 0) * offset).round();
      final usesJumuah =
          isFriday && prayer['prayer'] == 'dhuhr' && fridayIqamah != null;
      final iqamah = usesJumuah
          ? fridayIqamah
          : _roundUpToFive(adhan + (gap is int ? gap : 10));
      entries.add({
        'prayer': prayer['prayer'],
        'adhan': _hhmm(adhan),
        'iqamah': _hhmm(iqamah),
      });
    }
    return DaySchedule.fromMap(DaySchedule.dateKeyFor(date), {
      'prayers': entries,
      'notes': isFriday ? fridayNotes : null,
      'updatedBy': uid,
    })!;
  }

  static int _roundUpToFive(int minutes) => (minutes + 4) ~/ 5 * 5;

  static String _hhmm(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}
