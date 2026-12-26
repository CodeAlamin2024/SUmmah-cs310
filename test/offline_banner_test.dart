import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/providers/connection_provider.dart';

import 'support/fake_services.dart';

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded());

  testWidgets('The banner shows when the saved data is from', (tester) async {
    services.connection.online = false;
    services.preferences.lastUpdated = DateTime(2026, 12, 24, 18, 30);
    await tester.pumpWidget(SummahApp(services: services.app));
    await tester.pump();
    expect(find.textContaining('No connection'), findsNothing);

    await tester.pump(ConnectionProvider.offlineDelay);
    await tester.pump();

    expect(
      find.text(
        'No connection. Showing saved data from 24 Dec 2026, 18:30.',
      ),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('The banner disappears when the connection is back', (
    tester,
  ) async {
    services.connection.online = false;
    await tester.pumpWidget(SummahApp(services: services.app));
    await tester.pump();
    await tester.pump(ConnectionProvider.offlineDelay);
    await tester.pump();
    expect(find.textContaining('No connection'), findsOneWidget);

    services.connection.setOnline(true);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('No connection'), findsNothing);
    expect(services.preferences.lastUpdated, isNotNull);
  });
}
