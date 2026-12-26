import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/models/announcement.dart';

const formTitle = 'Lost keys at the masjid';

Widget launcher(Widget screen) {
  return Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<bool>(builder: (_) => screen)),
          child: const Text('Open'),
        ),
      ),
    ),
  );
}

Future<void> fillAnnouncement(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), formTitle);
  await tester.enterText(
    fields.at(1),
    'A set of keys was found next to the shoe racks after Isha.',
  );
  await tester.tap(find.byType(DropdownButtonFormField<AnnouncementCategory>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('General').last);
  await tester.pumpAndSettle();
}

Future<void> publishAnnouncement(WidgetTester tester) async {
  final publish = find.widgetWithText(FilledButton, 'Publish');
  await tester.ensureVisible(publish);
  await tester.tap(publish);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(TextButton, 'Publish'));
  await tester.pumpAndSettle();
}
