import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/prayer_schedule.dart';
import '../services/prayer_service.dart';
import '../services/service_exception.dart';
import '../services/timetable_service.dart';
import 'load_status.dart';

/// The prayer timetable, shared by Home (S1), the timetable (S2), the admin
/// dashboard (S7) and the timetable form (S9).
///
/// It listens to the data source, so a day saved on S9 appears on S1, S2
/// and S7 straight away, without a manual refresh.
class TimetableProvider extends ChangeNotifier {
  TimetableProvider(this._service) {
    _listen();
  }

  final TimetableService _service;
  StreamSubscription<List<DaySchedule>>? _subscription;

  LoadStatus _status = LoadStatus.loading;
  String? _errorMessage;
  Map<DateTime, DaySchedule> _days = {};

  LoadStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// The timetable for [date], or null if none has been published.
  DaySchedule? dayFor(DateTime date) => _days[PrayerService.dateOnly(date)];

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
    _subscription?.cancel();
    super.dispose();
  }
}
