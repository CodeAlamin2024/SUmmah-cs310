import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/adhan_times.dart';
import '../models/prayer_schedule.dart';
import '../services/adhan_cache_service.dart';
import '../services/prayer_service.dart';
import '../services/prayer_times_api.dart';
import '../services/service_exception.dart';
import '../services/timetable_service.dart';
import 'load_status.dart';

/// The prayer timetable, shared by Home (S1), the timetable (S2), the admin
/// dashboard (S7) and the timetable form (S9).
///
/// It listens to the data source, so a day saved on S9 appears on S1, S2
/// and S7 straight away, without a manual refresh.
class TimetableProvider extends ChangeNotifier {
  TimetableProvider(this._service, {this._prayerTimes, this._adhanCache}) {
    _listen();
  }

  final TimetableService _service;
  final PrayerTimesApi? _prayerTimes;
  final AdhanCacheService? _adhanCache;

  static const Map<Prayer, int> estimatedIqamahDelay = {
    Prayer.fajr: 20,
    Prayer.dhuhr: 15,
    Prayer.asr: 15,
    Prayer.maghrib: 7,
    Prayer.isha: 15,
  };

  static const String estimatedNote =
      'The masjid has not published iqamah times for this day yet, so they '
      'are estimated from the adhan times.';

  final Map<DateTime, AdhanTimes> _adhan = {};
  final Set<String> _requestedMonths = {};
  final Set<String> _failedMonths = {};
  final Map<String, DateTime> _savedMonths = {};
  String? _adhanError;
  bool _offline = false;
  bool _disposed = false;
  StreamSubscription<List<DaySchedule>>? _subscription;

  LoadStatus _status = LoadStatus.loading;
  String? _errorMessage;
  Map<DateTime, DaySchedule> _days = {};

  LoadStatus get status => _status;
  String? get errorMessage => _errorMessage;

  String? get adhanError => _adhanError;

  bool usesApiAdhan(DateTime date) =>
      _adhan.containsKey(PrayerService.dateOnly(date));

  DateTime? adhanSavedAt(DateTime date) =>
      _savedMonths['${date.year}-${date.month}'];

  DaySchedule? dayFor(DateTime date) {
    final key = PrayerService.dateOnly(date);
    _ensureMonth(key);
    final published = _days[key];
    final adhan = _adhan[key];
    if (adhan == null) return published;
    if (published == null) return _estimatedDay(key, adhan);
    return published.copyWith(
      prayers: [
        for (final entry in published.prayers)
          _withApiAdhan(entry, adhan.adhanFor(entry.prayer)),
      ],
    );
  }

  static PrayerSchedule _withApiAdhan(PrayerSchedule entry, DateTime? adhan) {
    if (adhan == null || adhan.isAfter(entry.iqamahTime)) return entry;
    return entry.copyWith(adhanTime: adhan);
  }

  static DaySchedule _estimatedDay(DateTime date, AdhanTimes adhan) {
    return DaySchedule(
      date: date,
      prayers: [
        for (final prayer in Prayer.values)
          if (adhan.adhanFor(prayer) case final time?)
            PrayerSchedule(
              date: date,
              prayer: prayer,
              adhanTime: time,
              iqamahTime: time.add(
                Duration(minutes: estimatedIqamahDelay[prayer] ?? 15),
              ),
            ),
      ],
      notes: estimatedNote,
    );
  }

  void _ensureMonth(DateTime date) {
    final api = _prayerTimes;
    if (api == null) return;
    final month = '${date.year}-${date.month}';
    if (!_requestedMonths.add(month)) return;
    _loadMonth(api, date.year, date.month, month);
  }

  Future<void> _loadMonth(
    PrayerTimesApi api,
    int year,
    int month,
    String key,
  ) async {
    await _showSavedMonth(year, month, key);
    try {
      final days = await api.fetchMonth(year, month);
      _addAdhan(days);
      _savedMonths.remove(key);
      await _adhanCache?.saveMonth(year, month, days);
      _failedMonths.remove(key);
      if (_failedMonths.isEmpty) _adhanError = null;
    } on Object catch (error) {
      _failedMonths.add(key);
      _adhanError = describeError(error);
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _showSavedMonth(int year, int month, String key) async {
    final saved = await _adhanCache?.loadMonth(year, month);
    if (saved == null || _disposed) return;
    _addAdhan(saved.days);
    _savedMonths[key] = saved.savedAt;
    notifyListeners();
  }

  void _addAdhan(List<AdhanTimes> days) {
    for (final day in days) {
      _adhan[PrayerService.dateOnly(day.date)] = day;
    }
  }

  void updateConnection({required bool offline}) {
    final isBack = _offline && !offline;
    _offline = offline;
    final api = _prayerTimes;
    if (!isBack || api == null) return;
    for (final key in _failedMonths.toList()) {
      final parts = key.split('-');
      _loadMonth(api, int.parse(parts[0]), int.parse(parts[1]), key);
    }
  }

  void retryAdhan() {
    _requestedMonths.removeAll(_failedMonths);
    _failedMonths.clear();
    _adhanError = null;
    notifyListeners();
  }

  /// Every published day, earliest first.
  List<DaySchedule> get scheduledDays =>
      _days.values.toList()..sort((a, b) => a.date.compareTo(b.date));

  void _listen() {
    _subscription?.cancel();
    _subscription = _service.watchDays().listen(
      (days) {
        _days = {for (final day in days) PrayerService.dateOnly(day.date): day};
        _status = LoadStatus.ready;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object error) {
        _status = LoadStatus.error;
        _errorMessage = describeError(error);
        notifyListeners();
      },
    );
  }

  /// Tries loading again after an error.
  void retry() {
    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();
    _listen();
  }

  /// Adds or replaces a day (S9). Pass the old date as [replacing] when the
  /// admin moved the day to another date.
  Future<void> saveDay(DaySchedule day, {DateTime? replacing}) =>
      _service.saveDay(day, replacing: replacing);

  /// Removes a day (S7, after confirmation).
  Future<void> deleteDay(DateTime date) => _service.deleteDay(date);

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
