import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summah/main.dart';
import 'package:summah/models/jumuah_info.dart';
import 'package:summah/screens/jumuah_form_screen.dart';

import 'support/fake_services.dart';

const _turkish = 'https://dinhizmetleri.diyanet.gov.tr/hutbe-tr.pdf';
const _english = 'https://dinhizmetleri.diyanet.gov.tr/hutbe-en.pdf';

JumuahInfo _withLinks(JumuahInfo info, {String? turkish, String? english}) {
  return JumuahInfo.fromMap({
    ...info.toMap(),
    'khutbahUrlTr': turkish,
    'khutbahUrlEn': english,
  });
}

Future<void> _openJumuahTab(WidgetTester tester, TestServices services) async {
  await tester.pumpWidget(SummahApp(services: services.app));
  await tester.pump();
  await tester.tap(find.widgetWithText(NavigationDestination, "Jumu'ah"));
  await tester.pump();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pump();
}

void main() {
  late TestServices services;

  setUp(() async => services = await TestServices.seeded());

  testWidgets('S4 opens the Turkish and English khutbah links', (tester) async {
    services.masjid.info = _withLinks(
      services.masjid.info!,
      turkish: _turkish,
      english: _english,
    );
    await _openJumuahTab(tester, services);

    await _tapText(tester, 'Turkish');
    await _tapText(tester, 'English');

    expect(services.links.opened, [Uri.parse(_turkish), Uri.parse(_english)]);
  });

  testWidgets('S4 links to the Diyanet archive when no link is set', (
    tester,
  ) async {
    await _openJumuahTab(tester, services);

    expect(find.text('Turkish'), findsNothing);
    expect(find.text('English'), findsNothing);

    await _tapText(tester, 'All khutbahs (Diyanet)');

    expect(services.links.opened.single.host, 'www.turkiye.gov.tr');
  });

  testWidgets('S4 shows a message when a link cannot be opened', (
    tester,
  ) async {
    services.links.succeeds = false;
    services.masjid.info = _withLinks(services.masjid.info!, turkish: _turkish);
    await _openJumuahTab(tester, services);

    await _tapText(tester, 'Turkish');
    await tester.pump();

    expect(find.text('Could not open the link.'), findsOneWidget);
  });

  testWidgets('S10 checks and saves the khutbah links', (tester) async {
    services.auth.signInAs(testAdmin);
    await tester.pumpWidget(
      SummahApp(
        services: services.app,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<bool>(
                    builder: (_) =>
                        JumuahFormScreen(initialInfo: services.masjid.info),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(3), 'diyanet hutbe');
    final save = find.widgetWithText(FilledButton, 'Save details');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();

    expect(find.text('Enter a full link starting with https://'), findsOneWidget);

    await tester.enterText(fields.at(3), _turkish);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(services.masjid.info!.khutbahUrlTr, _turkish);
    expect(services.masjid.info!.khutbahUrlEn, isNull);
  });
}
