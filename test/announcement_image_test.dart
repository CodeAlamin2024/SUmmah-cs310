import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/providers/connection_provider.dart';
import 'package:summah/widgets/announcement_card.dart';

import 'support/fake_services.dart';

void main() {
  testWidgets('A failed image loads again when the connection is back', (
    tester,
  ) async {
    final services = TestServices();
    services.connection.online = false;
    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: const Scaffold(
          body: AnnouncementImage(
            url: 'https://example.com/image.jpg',
            height: 120,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(ConnectionProvider.offlineDelay);
    await tester.pump();
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    final failedImage = tester.state(find.byType(Image));

    services.connection.setOnline(true);
    await tester.pump();
    await tester.pump();

    expect(tester.state(find.byType(Image)), isNot(same(failedImage)));
  });
}
