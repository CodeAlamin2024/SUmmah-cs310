import 'package:cloud_firestore/cloud_firestore.dart';

/// Helpers used by the `fromMap` constructors so that a missing, null or
/// wrongly typed field never crashes the app. Each one returns a safe
/// fallback instead of throwing.
class ModelParsing {
  ModelParsing._();

  /// A string, or [fallback] when the value is missing or not text.
  static String string(Object? value, {String fallback = ''}) {
    if (value is String) return value;
    if (value == null) return fallback;
    return value.toString();
  }

  /// A non-empty string, or null.
  static String? optionalString(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  /// A date from a Firestore [Timestamp], a [DateTime], milliseconds since
  /// epoch or an ISO-8601 string. Null when it cannot be read.
  static DateTime? date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  /// A list of non-empty strings; anything else in the list is skipped.
  static List<String> stringList(Object? value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
  }

  /// A map with string keys, or an empty map.
  static Map<String, dynamic> map(Object? value) {
    if (value is! Map) return <String, dynamic>{};
    return value.map((key, item) => MapEntry(key.toString(), item));
  }

  /// A list of maps; entries that are not maps are skipped.
  static List<Map<String, dynamic>> mapList(Object? value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is Map) map(item),
    ];
  }

  /// Minutes after midnight from "HH:mm", or null when it is not a valid time.
  static int? minutesOfDay(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// "HH:mm" for a time of day.
  static String hhmm(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}
