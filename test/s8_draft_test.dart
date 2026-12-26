import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/models/announcement.dart';
import 'package:summah/models/announcement_draft.dart';
import 'package:summah/models/app_user.dart';
import 'package:summah/screens/announcement_form_screen.dart';

import 'support/fake_services.dart';
import 'support/form_helpers.dart';

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded(signedIn: true));

  Future<void> openForm(WidgetTester tester) async {
    await tester.pumpWidget(
      SummahApp(
        key: UniqueKey(),
        services: services.app,
        home: launcher(const AnnouncementFormScreen()),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('S8 restores an unfinished announcement after a restart', (
    tester,
  ) async {
    await openForm(tester);
    await fillAnnouncement(tester);

    await openForm(tester);

    expect(
      find.text('Your unfinished announcement was restored.'),
      findsOneWidget,
    );
    expect(find.text(formTitle), findsOneWidget);
    expect(find.text('General'), findsOneWidget);
  });

  testWidgets('S8 removes the draft after publishing', (tester) async {
    await openForm(tester);
    await fillAnnouncement(tester);
    expect(services.preferences.drafts, isNotEmpty);

    await publishAnnouncement(tester);

    expect(services.preferences.drafts, isEmpty);
  });

  testWidgets('S8 does not show the draft of another admin', (tester) async {
    services.preferences.drafts[testAdmin.uid] = const AnnouncementDraft(
      title: formTitle,
      category: AnnouncementCategory.general,
    );
    services.auth.signInAs(
      const AppUser(uid: 'uid-other', email: 'other@summah.test'),
    );
    await openForm(tester);

    expect(find.text(formTitle), findsNothing);
    expect(find.textContaining('was restored'), findsNothing);
  });
}
