import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:summah/models/announcement.dart';
import 'package:summah/models/announcement_draft.dart';
import 'package:summah/services/preferences_service.dart';

void main() {
  test('settings are still there when the app is opened again', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final firstRun = SharedPreferencesService();
    await firstRun.saveAnnouncementFilter('events');
    await firstRun.saveHiddenAnnouncementIds(['a1', 'a2']);

    final secondRun = SharedPreferencesService();

    expect(await secondRun.loadAnnouncementFilter(), 'events');
    expect(await secondRun.loadHiddenAnnouncementIds(), ['a1', 'a2']);
  });

  test('saved settings of the wrong type fall back to the defaults', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'announcement_filter': 42,
          'hidden_announcement_ids': 'not a list',
        });
    final preferences = SharedPreferencesService();

    expect(await preferences.loadAnnouncementFilter(), isNull);
    expect(await preferences.loadHiddenAnnouncementIds(), isEmpty);
  });

  test('a draft is saved for one admin only', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await SharedPreferencesService().saveDraft(
      'admin-1',
      AnnouncementDraft(
        title: 'Quran class',
        category: AnnouncementCategory.events,
        eventAt: DateTime(2027, 1, 8, 19),
      ),
    );

    final preferences = SharedPreferencesService();
    final draft = await preferences.loadDraft('admin-1');

    expect(draft!.title, 'Quran class');
    expect(draft.category, AnnouncementCategory.events);
    expect(draft.eventAt, DateTime(2027, 1, 8, 19));
    expect(await preferences.loadDraft('admin-2'), isNull);
  });

  test('a broken draft is ignored', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          SharedPreferencesService.draftKeyFor('admin-1'): '{broken',
        });

    expect(await SharedPreferencesService().loadDraft('admin-1'), isNull);
  });
}
