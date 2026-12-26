import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/screens/announcement_form_screen.dart';
import 'package:summah/services/firestore_guard.dart';
import 'package:summah/services/service_exception.dart';

import 'support/fake_services.dart';
import 'support/form_helpers.dart';

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded(signedIn: true));

  testWidgets('A write without an answer stops waiting and is queued', (
    tester,
  ) async {
    Object? error;
    FirestoreGuard.run(() => Completer<void>().future).catchError((Object e) {
      error = e;
    });

    await tester.pump(const Duration(seconds: 1));
    expect(error, isNull);

    await tester.pump(FirestoreGuard.timeout);
    expect(error, isA<WriteQueuedException>());
  });

  testWidgets('S8 closes after an offline publish, so it is not sent twice', (
    tester,
  ) async {
    services.announcements.offline = true;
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

    expect(find.text('New announcement'), findsNothing);
    expect(find.textContaining('will be sent when you are online'), findsOneWidget);
    expect(
      services.announcements.items.where((a) => a.title == formTitle),
      hasLength(1),
    );
  });
}
