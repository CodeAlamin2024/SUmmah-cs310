import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/screens/admin_sign_in_screen.dart';

import 'support/fake_services.dart';

final _forgotButton = find.widgetWithText(TextButton, 'Forgot password?');

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded());

  testWidgets('S5 asks for the email before sending a reset link', (
    tester,
  ) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AdminSignInScreen()),
    );

    await tester.ensureVisible(_forgotButton);
    await tester.tap(_forgotButton);
    await tester.pump();

    expect(find.textContaining('Enter your email address above'), findsOneWidget);
    expect(find.text('Reset your password?'), findsNothing);
    expect(services.auth.passwordResets, isEmpty);
  });

  testWidgets('S5 sends a reset link after confirmation', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AdminSignInScreen()),
    );

    await tester.enterText(find.byType(TextFormField).at(0), testAdmin.email);
    await tester.ensureVisible(_forgotButton);
    await tester.tap(_forgotButton);
    await tester.pumpAndSettle();

    expect(find.text('Reset your password?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Send link'));
    await tester.pumpAndSettle();

    expect(services.auth.passwordResets, [testAdmin.email]);
    expect(
      find.text(
        'If an account exists for ${testAdmin.email}, a reset link is on its way.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('S5 sends nothing when the dialog is cancelled', (tester) async {
    await tester.pumpWidget(
      SummahApp(services: services.app, home: const AdminSignInScreen()),
    );

    await tester.enterText(find.byType(TextFormField).at(0), testAdmin.email);
    await tester.ensureVisible(_forgotButton);
    await tester.tap(_forgotButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(services.auth.passwordResets, isEmpty);
  });
}
