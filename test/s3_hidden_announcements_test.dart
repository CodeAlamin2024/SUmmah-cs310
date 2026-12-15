import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';

import 'support/fake_services.dart';

Future<void> _openAnnouncements(
  WidgetTester tester,
  TestServices services,
) async {
  await tester.pumpWidget(SummahApp(services: services.app));
  await tester.pump();
  await tester.tap(find.widgetWithText(NavigationDestination, 'Announcements'));
  await tester.pumpAndSettle();
}

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded());

  testWidgets('S3 opens the hidden list and shows one announcement again', (
    tester,
  ) async {
    final first = services.announcements.snapshot.first;
    services.preferences.hiddenIds = [first.id];
    await _openAnnouncements(tester, services);

    await tester.tap(find.text('Hidden (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Hidden announcements'), findsOneWidget);
    expect(find.text(first.title), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Show again'));
    await tester.pumpAndSettle();

    expect(services.preferences.hiddenIds, isEmpty);
    expect(find.text('Nothing hidden'), findsOneWidget);
    expect(find.text('"${first.title}" is visible again'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.textContaining('Hidden ('), findsNothing);
    expect(find.text(first.title), findsWidgets);
  });

  testWidgets('Show all again brings back every hidden announcement', (
    tester,
  ) async {
    final items = services.announcements.snapshot;
    services.preferences.hiddenIds = [items[0].id, items[1].id];
    await _openAnnouncements(tester, services);

    await tester.tap(find.text('Hidden (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Show all again'));
    await tester.pumpAndSettle();

    expect(services.preferences.hiddenIds, isEmpty);
    expect(find.text('All announcements are visible again'), findsOneWidget);
  });

  testWidgets('S3 has no hidden button when nothing is hidden', (tester) async {
    services.preferences.hiddenIds = ['deleted-announcement'];
    await _openAnnouncements(tester, services);

    expect(find.textContaining('Hidden ('), findsNothing);
  });
}
