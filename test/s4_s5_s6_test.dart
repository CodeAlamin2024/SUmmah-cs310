import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/screens/admin_sign_in_screen.dart';
import 'package:summah/screens/create_account_screen.dart';

import 'support/fake_services.dart';

final _createButton = find.widgetWithText(FilledButton, 'Create account');
final _signInButton = find.widgetWithText(FilledButton, 'Sign in');

Future<void> _fillSignIn(
  WidgetTester tester,
  String email,
  String password,
) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  await tester.ensureVisible(_signInButton);
  await tester.tap(_signInButton);
  await tester.pumpAndSettle();
}

Future<void> _fillSignUp(WidgetTester tester, String email) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Mustafa EsadHasozhan');
  await tester.enterText(fields.at(1), email);
  await tester.enterText(fields.at(2), 'password123');
  await tester.enterText(fields.at(3), 'password123');
  await tester.ensureVisible(_createButton);
  await tester.tap(_createButton);
  await tester.pumpAndSettle();
}

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded());

  testWidgets('S5 shows inline errors when submitted empty', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AdminSignInScreen()),
    );

    await tester.tap(_signInButton);
    await tester.pump();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('S5 shows a clear message for a wrong password', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AdminSignInScreen()),
    );

    await _fillSignIn(tester, testAdmin.email, 'wrong-password');

    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(services.auth.currentUser, isNull);
  });

  testWidgets('S5 signs in and opens the dashboard', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AdminSignInScreen()),
    );

    await _fillSignIn(tester, testAdmin.email, testPassword);

    expect(find.text('Admin dashboard'), findsOneWidget);
    expect(find.text('Signed in as Test Admin'), findsOneWidget);
  });

  testWidgets('S6 creates an account, shows D1 and opens the dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const CreateAccountScreen()),
    );

    await _fillSignUp(tester, 'mustafa@sabanciuniv.edu');

    expect(find.text('Account created'), findsOneWidget);
    expect(services.auth.currentUser?.email, 'mustafa@sabanciuniv.edu');

    await tester.tap(find.text('Go to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Admin dashboard'), findsOneWidget);
    // A new admin has not published anything yet.
    expect(
      find.textContaining('You have not published any announcements'),
      findsOneWidget,
    );
  });

  testWidgets('S6 explains when the email is already in use', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const CreateAccountScreen()),
    );

    await _fillSignUp(tester, testAdmin.email);

    expect(
      find.text('An account already exists for this email. Sign in instead.'),
      findsOneWidget,
    );
  });

  testWidgets('S6 reports mismatching passwords', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const CreateAccountScreen()),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'different1');

    await tester.ensureVisible(_createButton);
    await tester.tap(_createButton);
    await tester.pump();

    expect(find.text("Passwords don't match"), findsOneWidget);
  });

  testWidgets('S4 hides a Friday update and Undo restores it', (tester) async {
    await tester.pumpWidget(SummahApp(services: services.app));
    await tester.pump();
    await tester.tap(find.widgetWithText(NavigationDestination, "Jumu'ah"));
    await tester.pump();

    const title = "Arrive early for Jumu'ah";
    await tester.ensureVisible(find.text(title));
    expect(find.text(title), findsOneWidget);
    expect(find.text('Sabancı University Masjid'), findsWidgets);

    await tester.tap(find.byTooltip('Remove update').first);
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
  });

  testWidgets("S4 shows an empty state before Jumu'ah details are published", (
    tester,
  ) async {
    services.masjid.info = null;
    await tester.pumpWidget(SummahApp(services: services.app));
    await tester.pump();
    await tester.tap(find.widgetWithText(NavigationDestination, "Jumu'ah"));
    await tester.pump();

    expect(find.text("No Jumu'ah details yet"), findsOneWidget);
  });

  testWidgets('App starts without errors', (tester) async {
    await tester.pumpWidget(SummahApp(services: services.app));
    await tester.pump();
    expect(find.text('SUmmah'), findsWidgets);
    expect(find.byTooltip('Admin sign in'), findsOneWidget);
  });

  testWidgets('A signed-in admin stays signed in when the app is reopened', (
    tester,
  ) async {
    services.auth.signInAs(testAdmin);
    await tester.pumpWidget(SummahApp(services: services.app));
    await tester.pump();

    expect(find.byTooltip('Admin dashboard'), findsOneWidget);
    await tester.tap(find.byTooltip('Admin dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Signed in as Test Admin'), findsOneWidget);
  });
}
