import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/adhan_times.dart';
import '../models/model_parsing.dart';
import 'service_exception.dart';

abstract class PrayerTimesApi {
  Future<List<AdhanTimes>> fetchMonth(int year, int month);
}

class AladhanPrayerTimesApi implements PrayerTimesApi {
  AladhanPrayerTimesApi({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const double latitude = 40.8906;
  static const double longitude = 29.3790;
  static const int diyanetMethod = 13;
  static const Duration timeout = Duration(seconds: 10);

  static Uri monthUri(int year, int month) {
    return Uri.https('api.aladhan.com', '/v1/calendar/$year/$month', {
      'latitude': '$latitude',
      'longitude': '$longitude',
      'method': '$diyanetMethod',
      'timezonestring': 'Europe/Istanbul',
    });
  }

  @override
  Future<List<AdhanTimes>> fetchMonth(int year, int month) async {
    final http.Response response;
    try {
      response = await _client.get(monthUri(year, month)).timeout(timeout);
    } on TimeoutException {
      throw const ServiceException(
        'The prayer-times service is taking too long to respond.',
      );
    } on http.ClientException {
      throw const ServiceException(
        'Could not reach the prayer-times service. '
        'Check your internet connection.',
      );
    }

    if (response.statusCode != 200) {
      throw ServiceException(
        'The prayer-times service returned an error '
        '(${response.statusCode}).',
      );
    }

    final Object? body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw const ServiceException(_unreadable);
    }

    final data = body is Map ? body['data'] : null;
    if (data is! List) throw const ServiceException(_unreadable);

    return [
      for (final entry in data)
        if (entry is Map) ?AdhanTimes.fromJson(ModelParsing.map(entry)),
    ];
  }

  static const String _unreadable =
      'The prayer-times service sent data that could not be read.';
}
