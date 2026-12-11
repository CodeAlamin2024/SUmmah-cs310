import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/screens/admin_dashboard_screen.dart';
import 'package:summah/screens/admin_gate.dart';
import 'package:summah/screens/jumuah_form_screen.dart';

import 'support/fake_services.dart';

const _dashboard = AdminGate(child: AdminDashboardScreen());

final _saveButton = find.widgetWithText(FilledButton, 'Save details');

Future<void> _saveAndConfirm(WidgetTester tester) async {
  await tester.ensureVisible(_saveButton);
  await tester.tap(_saveButton);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(TextButton, 'Save'));
  await tester.pumpAndSettle();
}

void main() {
  late TestServices seeded;

  setUp(() async => seeded = await TestServices.seeded(signedIn: true));

  testWidgets('S10 edits the Jumu\'ah details from S7 and saves them', (
    tester,
  ) async {
    final services = seeded;
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    expect(find.text('Khutbah 13:00  ·  Salah 13:20'), findsOneWidget);

    final editButton = find.widgetWithText(TextButton, "Edit Jumu'ah");
    await tester.ensureVisible(editButton);
    await tester.tap(editButton);
    await tester.pumpAndSettle();

    expect(find.text("Edit Jumu'ah"), findsOneWidget);
    expect(find.text('Sabancı University Masjid'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'FENS Hall');

    final addNotice = find.text('Add notice');
    await tester.ensureVisible(addNotice);
    await tester.tap(addNotice);
    await tester.pump();
    await tester.enterText(
      find.byType(TextFormField).last,
      'Wudu area is under repair this week.',
    );

    await _saveAndConfirm(tester);

    final saved = services.masjid.info!;
    expect(saved.locationName, 'FENS Hall');
    expect(saved.notices.last, 'Wudu area is under repair this week.');
    expect(saved.updatedBy, testAdmin.uid);
    expect(find.text('Admin dashboard'), findsOneWidget);
    expect(find.text("Jumu'ah details saved"), findsOneWidget);
  });

  testWidgets('S10 shows inline errors and saves nothing when empty', (
    tester,
  ) async {
    final services = TestServices();
    services.auth.addAccount(testAdmin, testPassword);
    services.auth.signInAs(testAdmin);

    await tester.pumpWidget(
      SummahApp(services: services.app, home: const JumuahFormScreen()),
    );
    await tester.pump();

    await tester.ensureVisible(_saveButton);
    await tester.tap(_saveButton);
    await tester.pump();

    expect(find.text('Enter the location'), findsOneWidget);
    expect(find.text('Enter a short note'), findsNWidgets(2));
    expect(find.text("Save Jumu'ah details?"), findsNothing);
    expect(services.masjid.info, isNull);
  });

  testWidgets('S10 publishes the first Jumu\'ah details and S7 updates', (
    tester,
  ) async {
    final services = TestServices();
    services.auth.addAccount(testAdmin, testPassword);
    services.auth.signInAs(testAdmin);

    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    expect(find.text('Not published yet'), findsOneWidget);

    final publishButton = find.widgetWithText(TextButton, 'Publish');
    await tester.ensureVisible(publishButton);
    await tester.tap(publishButton);
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Sabancı University Masjid');
    await tester.enterText(fields.at(1), 'Main prayer hall.');
    await tester.enterText(fields.at(2), 'Khutbah in Turkish.');

    await _saveAndConfirm(tester);

    final saved = services.masjid.info!;
    expect(saved.khutbahTime, '13:00');
    expect(saved.salahTime, '13:20');
    expect(saved.notices, isEmpty);
    expect(find.text('Khutbah 13:00  ·  Salah 13:20'), findsOneWidget);
  });
}
