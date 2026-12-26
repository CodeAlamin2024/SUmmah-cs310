import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/screens/announcement_form_screen.dart';

import 'support/fake_services.dart';
import 'support/form_helpers.dart';

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded(signedIn: true));

  testWidgets('S8 cannot be closed while the announcement is being saved', (
    tester,
  ) async {
    final answer = Completer<void>();
    services.announcements.createDelay = answer.future;
    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: launcher(const AnnouncementFormScreen()),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await fillAnnouncement(tester);
    await publishAnnouncement(tester);

    expect(find.text('Publishing…'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('New announcement'), findsOneWidget);

    answer.complete();
    await tester.pumpAndSettle();

    expect(find.text('New announcement'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('S8 Cancel asks before unsaved edits are lost', (tester) async {
    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: launcher(const AnnouncementFormScreen()),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await fillAnnouncement(tester);

    final cancel = find.text('Cancel');
    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text(formTitle), findsOneWidget);
  });
}
