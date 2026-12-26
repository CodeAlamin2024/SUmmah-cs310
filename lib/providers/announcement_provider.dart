import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/announcement.dart';
import '../models/announcement_draft.dart';
import '../services/announcement_service.dart';
import '../services/preferences_service.dart';
import '../services/service_exception.dart';
import 'load_status.dart';

/// The masjid's announcements, shared by Home (S1), Announcements (S3), the
/// detail screen (S3.1), Jumu'ah (S4), the admin dashboard (S7) and the
/// announcement form (S8).
///
/// It also holds two settings that are saved with Shared Preferences and
/// restored when the app is reopened: the category selected on S3 and the
/// announcements a student hid on this device.
class AnnouncementProvider extends ChangeNotifier {
  AnnouncementProvider(this._service, this._preferences) {
    _listen();
    _loadSettings();
  }

  final AnnouncementService _service;
  final PreferencesService _preferences;
  StreamSubscription<List<Announcement>>? _subscription;

  LoadStatus _status = LoadStatus.loading;
  String? _errorMessage;
  List<Announcement> _all = const [];
  final Set<String> _hiddenIds = {};
  AnnouncementCategory? _filter;
  bool _disposed = false;

  LoadStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// Every announcement, newest first.
  List<Announcement> get allAnnouncements => _all;

  /// Announcements this student has not hidden, newest first.
  List<Announcement> get visibleAnnouncements =>
      _all.where((a) => !_hiddenIds.contains(a.id)).toList();

  /// The category selected on S3, or null for all.
  AnnouncementCategory? get filter => _filter;

  /// Visible announcements in the selected category.
  List<Announcement> get filteredAnnouncements {
    final filter = _filter;
    if (filter == null) return visibleAnnouncements;
    return visibleAnnouncements.where((a) => a.category == filter).toList();
  }

  /// Visible announcements in [category] (the Friday updates on S4).
  List<Announcement> visibleIn(AnnouncementCategory category) =>
      visibleAnnouncements.where((a) => a.category == category).toList();

  /// The announcements an admin published. Each admin manages only their
  /// own on S7.
  List<Announcement> byAuthor(String uid) =>
      _all.where((a) => a.authorId == uid).toList();

  bool get hasHiddenAnnouncements => _hiddenIds.isNotEmpty;

  List<Announcement> get hiddenAnnouncements =>
      _all.where((a) => _hiddenIds.contains(a.id)).toList();

  bool isHidden(String id) => _hiddenIds.contains(id);

  Announcement? announcementById(String id) {
    for (final announcement in _all) {
      if (announcement.id == id) return announcement;
    }
    return null;
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = _service.watchAnnouncements().listen(
      (announcements) {
        _all = announcements;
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

  Future<void> _loadSettings() async {
    final filterName = await _preferences.loadAnnouncementFilter();
    final hidden = await _preferences.loadHiddenAnnouncementIds();
    if (_disposed) return;
    _filter = AnnouncementCategory.tryFromName(filterName);
    _hiddenIds
      ..clear()
      ..addAll(hidden);
    notifyListeners();
  }

  /// Tries loading again after an error.
  void retry() {
    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();
    _listen();
  }

  // --- Settings (Shared Preferences) ----------------------------------------

  void setFilter(AnnouncementCategory? category) {
    if (_filter == category) return;
    _filter = category;
    notifyListeners();
    _preferences.saveAnnouncementFilter(category?.name);
  }

  /// Hides an announcement on this device only (S3, S4). The official
  /// announcement is not deleted; only its admin can do that on S7.
  void hide(String id) {
    if (!_hiddenIds.add(id)) return;
    notifyListeners();
    _saveHidden();
  }

  void unhide(String id) {
    if (!_hiddenIds.remove(id)) return;
    notifyListeners();
    _saveHidden();
  }

  void unhideAll() {
    if (_hiddenIds.isEmpty) return;
    _hiddenIds.clear();
    notifyListeners();
    _saveHidden();
  }

  /// Clears the filter and brings back hidden announcements.
  void showAll() {
    _hiddenIds.clear();
    _filter = null;
    notifyListeners();
    _saveHidden();
    _preferences.saveAnnouncementFilter(null);
  }

  void _saveHidden() =>
      _preferences.saveHiddenAnnouncementIds(_hiddenIds.toList());

  Future<AnnouncementDraft?> loadDraft(String uid) =>
      _preferences.loadDraft(uid);

  Future<void> saveDraft(String uid, AnnouncementDraft draft) =>
      _preferences.saveDraft(uid, draft);

  // --- Create, update, delete (admins) --------------------------------------

  /// Publishes a new announcement (S8). It appears on every screen as soon
  /// as the data source reports it.
  Future<Announcement> create(Announcement announcement) =>
      _service.create(announcement);

  /// Saves an edited announcement (S8 in edit mode).
  Future<void> update(Announcement announcement) =>
      _service.update(announcement);

  /// Deletes an announcement for everyone (S7, after confirmation).
  Future<void> delete(String id) async {
    await _service.delete(id);
    if (_hiddenIds.remove(id)) _saveHidden();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
