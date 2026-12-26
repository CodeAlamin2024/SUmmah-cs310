import 'package:shared_preferences/shared_preferences.dart';

/// User settings kept on the device, restored when the app is reopened.
abstract class PreferencesService {
  /// The category selected on S3 ("events"), or null for "All".
  Future<String?> loadAnnouncementFilter();

  Future<void> saveAnnouncementFilter(String? category);

  /// Announcements the student hid on S3 or S4.
  Future<List<String>> loadHiddenAnnouncementIds();

  Future<void> saveHiddenAnnouncementIds(List<String> ids);

  Future<DateTime?> loadLastUpdated();

  Future<void> saveLastUpdated(DateTime time);
}

/// [PreferencesService] backed by Shared Preferences.
///
/// A settings failure must never break the app, so errors fall back to the
/// defaults ("All", nothing hidden) instead of being thrown.
class SharedPreferencesService implements PreferencesService {
  SharedPreferencesService({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  static const String _filterKey = 'announcement_filter';
  static const String _hiddenKey = 'hidden_announcement_ids';
  static const String _lastUpdatedKey = 'last_updated';

  @override
  Future<String?> loadAnnouncementFilter() async {
    try {
      return await _preferences.getString(_filterKey);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> saveAnnouncementFilter(String? category) async {
    try {
      if (category == null) {
        await _preferences.remove(_filterKey);
      } else {
        await _preferences.setString(_filterKey, category);
      }
    } on Object {
      // Keep the in-memory choice; it will simply not survive a restart.
    }
  }

  @override
  Future<List<String>> loadHiddenAnnouncementIds() async {
    try {
      return await _preferences.getStringList(_hiddenKey) ?? const [];
    } on Object {
      return const [];
    }
  }

  @override
  Future<void> saveHiddenAnnouncementIds(List<String> ids) async {
    try {
      await _preferences.setStringList(_hiddenKey, ids);
    } on Object {
      // As above: not saved, but the app keeps working.
    }
  }

  @override
  Future<DateTime?> loadLastUpdated() async {
    try {
      final text = await _preferences.getString(_lastUpdatedKey);
      return text == null ? null : DateTime.tryParse(text);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> saveLastUpdated(DateTime time) async {
    try {
      await _preferences.setString(_lastUpdatedKey, time.toIso8601String());
    } on Object {
      return;
    }
  }
}
