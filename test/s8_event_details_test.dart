import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/models/announcement.dart';
import 'package:summah/screens/admin_dashboard_screen.dart';
import 'package:summah/screens/admin_gate.dart';
import 'package:summah/screens/announcement_form_screen.dart';

import 'support/fake_services.dart';

const _dashboard = AdminGate(child: AdminDashboardScreen());

Widget _launcher(Widget screen) {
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

Future<void> _chooseCategory(WidgetTester tester, String label) async {
  await tester.tap(find.byType(DropdownButtonFormField<AnnouncementCategory>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _submitAndConfirm(
  WidgetTester tester, {
  required String button,
  required String confirm,
}) async {
  final submit = find.widgetWithText(FilledButton, button);
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(TextButton, confirm));
  await tester.pumpAndSettle();
}

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded(signedIn: true));

  testWidgets('S8 asks for the event time and location for Events', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AnnouncementFormScreen()),
    );

    expect(find.text('Event location'), findsNothing);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Sisters circle');
    await tester.enterText(
      fields.at(1),
      'A weekly reading circle for sisters, all levels welcome.',
    );
    await _chooseCategory(tester, 'Events');

    expect(find.text('Event location'), findsOneWidget);

    final publish = find.widgetWithText(FilledButton, 'Publish');
    await tester.ensureVisible(publish);
    await tester.tap(publish);
    await tester.pump();

    expect(find.text('Choose the event date and time'), findsOneWidget);
    expect(find.text('Enter the event location'), findsOneWidget);
    expect(find.text('Publish announcement?'), findsNothing);
  });

  testWidgets('S8 publishes an event with date, time and location', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    await tester.tap(find.text('New announcement'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Masjid cleaning day');
    await tester.enterText(
      fields.at(1),
      'Volunteers clean the prayer hall and the wudu area together.',
    );
    await _chooseCategory(tester, 'Events');

    final picker = find.text('Choose date and time');
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(2), 'Prayer hall');
    await _submitAndConfirm(tester, button: 'Publish', confirm: 'Publish');

    final saved = services.announcements.items.firstWhere(
      (a) => a.title == 'Masjid cleaning day',
    );
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    expect(saved.category, AnnouncementCategory.events);
    expect(saved.location, 'Prayer hall');
    expect(saved.eventAt, isNotNull);
    expect(saved.eventAt!.day, tomorrow.day);
    expect(saved.eventAt!.hour, 19);
    expect(saved.eventTime, endsWith('19:00'));
    expect(saved.authorId, testAdmin.uid);
  });

  testWidgets('S8 keeps an existing event time when only the place changes', (
    tester,
  ) async {
    final event = services.announcements.items.firstWhere(
      (a) => a.category == AnnouncementCategory.events,
    );

    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: _launcher(AnnouncementFormScreen(initialAnnouncement: event)),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text(event.eventTime!), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(2), 'Library hall');
    await _submitAndConfirm(tester, button: 'Save changes', confirm: 'Save');

    final saved = services.announcements.items.firstWhere(
      (a) => a.id == event.id,
    );
    expect(saved.location, 'Library hall');
    expect(saved.eventTime, event.eventTime);
  });

  testWidgets('S8 clears event details when the category is not Events', (
    tester,
  ) async {
    final event = services.announcements.items.firstWhere(
      (a) => a.category == AnnouncementCategory.events,
    );

    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: _launcher(AnnouncementFormScreen(initialAnnouncement: event)),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await _chooseCategory(tester, 'General');
    expect(find.text('Event location'), findsNothing);

    await _submitAndConfirm(tester, button: 'Save changes', confirm: 'Save');

    final saved = services.announcements.items.firstWhere(
      (a) => a.id == event.id,
    );
    expect(saved.category, AnnouncementCategory.general);
    expect(saved.location, isNull);
    expect(saved.eventTime, isNull);
    expect(saved.eventAt, isNull);
  });
}
