import 'model_parsing.dart';

/// The five daily prayers, in order, with their Arabic names.
enum Prayer {
  fajr('Fajr', 'الفجر'),
  dhuhr('Dhuhr', 'الظهر'),
  asr('Asr', 'العصر'),
  maghrib('Maghrib', 'المغرب'),
  isha('Isha', 'العشاء');

  const Prayer(this.label, this.arabicName);

  final String label;
  final String arabicName;

  /// The prayer stored under [name], or null when it is not recognised.
  static Prayer? tryFromName(Object? name) {
    for (final prayer in values) {
      if (prayer.name == name) return prayer;
    }
    return null;
  }
}

/// One prayer on one date: its adhan time and the masjid's iqamah time.
///
/// Times are Türkiye wall-clock times, stored as UTC values whose hour and
/// minute read as Istanbul time. That way comparisons and countdowns never
/// depend on the phone's own time zone (see PrayerService). In Firestore
/// they are kept as "HH:mm" text inside the day's document.
class PrayerSchedule {
  const PrayerSchedule({
    required this.date,
    required this.prayer,
    required this.adhanTime,
    required this.iqamahTime,
  });

  /// Reads one entry of a day's `prayers` list. Returns null when the prayer
  /// name or a time is missing or invalid, so a bad entry is skipped instead
  /// of crashing the timetable.
  static PrayerSchedule? fromMap(DateTime date, Map<String, dynamic> map) {
    final prayer = Prayer.tryFromName(map['prayer']);
    final adhan = ModelParsing.minutesOfDay(map['adhan']);
    final iqamah = ModelParsing.minutesOfDay(map['iqamah']);
    if (prayer == null || adhan == null || iqamah == null) return null;
    return PrayerSchedule(
      date: date,
      prayer: prayer,
      adhanTime: _at(date, adhan),
      iqamahTime: _at(date, iqamah),
    );
  }

  /// The calendar day (midnight) this entry belongs to.
  final DateTime date;
  final Prayer prayer;
  final DateTime adhanTime;
  final DateTime iqamahTime;

  String get prayerName => prayer.label;

  Map<String, dynamic> toMap() {
    return {
      'prayer': prayer.name,
      'adhan': ModelParsing.hhmm(adhanTime),
      'iqamah': ModelParsing.hhmm(iqamahTime),
    };
  }

  PrayerSchedule copyWith({DateTime? adhanTime, DateTime? iqamahTime}) {
    return PrayerSchedule(
      date: date,
      prayer: prayer,
      adhanTime: adhanTime ?? this.adhanTime,
      iqamahTime: iqamahTime ?? this.iqamahTime,
    );
  }

  static DateTime _at(DateTime date, int minutes) => DateTime.utc(
    date.year,
    date.month,
    date.day,
    minutes ~/ 60,
    minutes % 60,
  );
}

/// The masjid's timetable for one day: the five prayers plus optional notes.
/// Stored in the Firestore `timetable` collection, one document per date
/// with the date ("2026-12-06") as its ID.
class DaySchedule {
  const DaySchedule({
    required this.date,
    required this.prayers,
    this.notes,
    this.updatedBy,
  });

  /// Reads a day's document. Returns null when the date cannot be read;
  /// prayers with missing or invalid times are left out, and the rest are
  /// kept in Fajr-to-Isha order.
  static DaySchedule? fromMap(String id, Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    final date = parseDateKey(data['date']) ?? parseDateKey(id);
    if (date == null) return null;

    final prayers = <PrayerSchedule>[
      for (final entry in ModelParsing.mapList(data['prayers']))
        ?PrayerSchedule.fromMap(date, entry),
    ]..sort((a, b) => a.prayer.index.compareTo(b.prayer.index));

    return DaySchedule(
      date: date,
      prayers: prayers,
      notes: ModelParsing.optionalString(data['notes']),
      updatedBy: ModelParsing.optionalString(data['updatedBy']),
    );
  }

  /// Midnight of the day, as a UTC value (see [PrayerSchedule]).
  final DateTime date;

  /// Normally five entries, Fajr to Isha.
  final List<PrayerSchedule> prayers;

  /// Optional notes from the masjid for this day.
  final String? notes;

  /// The admin who last saved this day (Firebase Auth user ID).
  final String? updatedBy;

  /// The document ID and `date` field, e.g. "2026-12-06".
  String get dateKey => DaySchedule.dateKeyFor(date);

  Map<String, dynamic> toMap() {
    return {
      'date': dateKey,
      'prayers': [for (final prayer in prayers) prayer.toMap()],
      'notes': notes,
      'updatedBy': updatedBy,
    };
  }

  DaySchedule copyWith({
    List<PrayerSchedule>? prayers,
    String? notes,
    String? updatedBy,
  }) {
    return DaySchedule(
      date: date,
      prayers: prayers ?? this.prayers,
      notes: notes ?? this.notes,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  /// "2026-12-06" for any date.
  static String dateKeyFor(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// The UTC midnight for a "2026-12-06" key, or null when it is not one.
  static DateTime? parseDateKey(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return DateTime.utc(year, month, day);
  }
}
