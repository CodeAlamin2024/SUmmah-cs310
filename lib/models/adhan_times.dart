import 'model_parsing.dart';
import 'prayer_schedule.dart';

class AdhanTimes {
  const AdhanTimes({required this.date, required this.minutes});

  static const Map<Prayer, String> jsonKeys = {
    Prayer.fajr: 'Fajr',
    Prayer.dhuhr: 'Dhuhr',
    Prayer.asr: 'Asr',
    Prayer.maghrib: 'Maghrib',
    Prayer.isha: 'Isha',
  };

  static AdhanTimes? fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    final timings = ModelParsing.map(data['timings']);
    final gregorian = ModelParsing.map(
      ModelParsing.map(data['date'])['gregorian'],
    );
    final date = _parseDate(gregorian['date']);
    if (date == null) return null;

    final minutes = <Prayer, int>{};
    for (final entry in jsonKeys.entries) {
      final value = _parseTime(timings[entry.value]);
      if (value != null) minutes[entry.key] = value;
    }
    if (minutes.length != jsonKeys.length) return null;
    return AdhanTimes(date: date, minutes: minutes);
  }

  final DateTime date;
  final Map<Prayer, int> minutes;

  DateTime? adhanFor(Prayer prayer) {
    final value = minutes[prayer];
    if (value == null) return null;
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
      value ~/ 60,
      value % 60,
    );
  }

  Map<String, dynamic> toJson() {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return {
      'timings': {
        for (final entry in jsonKeys.entries)
          entry.value: ModelParsing.hhmm(adhanFor(entry.key)!),
      },
      'date': {
        'gregorian': {'date': '$day-$month-${date.year}'},
      },
    };
  }

  static int? _parseTime(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(value);
    if (match == null) return null;
    return ModelParsing.minutesOfDay('${match.group(1)}:${match.group(2)}');
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(value.trim());
    if (match == null) return null;
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return DateTime.utc(year, month, day);
  }
}
