import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/screens/admin_dashboard_screen.dart';
import 'package:summah/screens/admin_gate.dart';
import 'package:summah/screens/profile_screen.dart';
import 'package:summah/services/service_exception.dart';

import 'support/fake_services.dart';

const _dashboard = AdminGate(child: AdminDashboardScreen());
const _profile = AdminGate(child: ProfileScreen());

final _saveButton = find.widgetWithText(FilledButton, 'Save profile');

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded(signedIn: true));

  testWidgets('S11 opens from S7, saves the name and S7 shows it', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: _dashboard),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Your profile'));
    await tester.pumpAndSettle();

    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Test Admin'), findsOneWidget);
    expect(find.text(testAdmin.email), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Mustafa Esad Hasözhan');
    await tester.ensureVisible(_saveButton);
    await tester.tap(_saveButton);
    await tester.pumpAndSettle();

    expect(
      services.profile.profiles[testAdmin.uid]!.fullName,
      'Mustafa Esad Hasözhan',
    );
    expect(find.text('Profile updated'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Signed in as Mustafa Esad Hasözhan'), findsOneWidget);
  });

  testWidgets('S11 shows an inline error and saves nothing for an empty name', (
    tester,
  ) async {
    await tester.pumpWidget(SummahApp(services: services.app, home: _profile));
    await tester.pump();

    await tester.enterText(find.byType(TextFormField), ' ');
    await tester.ensureVisible(_saveButton);
    await tester.tap(_saveButton);
    await tester.pump();

    expect(find.text('Enter your full name'), findsOneWidget);
    expect(services.profile.profiles[testAdmin.uid]!.fullName, 'Test Admin');
  });

  testWidgets('S11 creates the profile when none is stored yet', (
    tester,
  ) async {
    services.profile.profiles.clear();

    await tester.pumpWidget(SummahApp(services: services.app, home: _profile));
    await tester.pump();

    expect(find.textContaining('No profile is saved'), findsOneWidget);

    await tester.ensureVisible(_saveButton);
    await tester.tap(_saveButton);
    await tester.pumpAndSettle();

    final saved = services.profile.profiles[testAdmin.uid]!;
    expect(saved.fullName, 'Test Admin');
    expect(saved.email, testAdmin.email);
    expect(find.textContaining('No profile is saved'), findsNothing);
  });

  testWidgets('S11 shows an error with Try again when loading fails', (
    tester,
  ) async {
    services.profile.loadError = const ServiceException(
      'The database refused access.',
    );

    await tester.pumpWidget(SummahApp(services: services.app, home: _profile));
    await tester.pump();

    expect(find.text('Could not load your profile'), findsOneWidget);
    expect(find.text('The database refused access.'), findsOneWidget);
  });
}
