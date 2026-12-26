import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/adhan_times.dart';
import '../models/model_parsing.dart';

class SavedAdhanMonth {
  const SavedAdhanMonth({required this.days, required this.savedAt});

  final List<AdhanTimes> days;
  final DateTime savedAt;
}

abstract class AdhanCacheService {
  Future<SavedAdhanMonth?> loadMonth(int year, int month);

  Future<void> saveMonth(int year, int month, List<AdhanTimes> days);
}

class SharedPreferencesAdhanCache implements AdhanCacheService {
  SharedPreferencesAdhanCache({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  static const String prefix = 'adhan_times_';

  static String keyFor(int year, int month) => '$prefix$year-$month';

  @override
  Future<SavedAdhanMonth?> loadMonth(int year, int month) async {
    try {
      final text = await _preferences.getString(keyFor(year, month));
      if (text == null) return null;

      final data = ModelParsing.map(jsonDecode(text));
      final savedAt = ModelParsing.date(data['savedAt']);
      final days = [
        for (final entry in ModelParsing.mapList(data['days']))
          ?AdhanTimes.fromJson(entry),
      ];
      if (savedAt == null || days.isEmpty) return null;
      return SavedAdhanMonth(days: days, savedAt: savedAt);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> saveMonth(int year, int month, List<AdhanTimes> days) async {
    final now = DateTime.now();
    final next = DateTime(now.year, now.month + 1);
    final keep = [keyFor(now.year, now.month), keyFor(next.year, next.month)];
    final key = keyFor(year, month);
    if (!keep.contains(key) || days.isEmpty) return;

    try {
      await _preferences.setString(
        key,
        jsonEncode({
          'savedAt': now.toIso8601String(),
          'days': [for (final day in days) day.toJson()],
        }),
      );
      for (final saved in await _preferences.getKeys()) {
        if (saved.startsWith(prefix) && !keep.contains(saved)) {
          await _preferences.remove(saved);
        }
      }
    } on Object {
      return;
    }
  }
}
