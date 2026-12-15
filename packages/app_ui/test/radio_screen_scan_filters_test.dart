import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, TextField;

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  testWidgets(
    'RadioScreen scan filters forward genre/country/bitrate to the controller',
    (tester) async {
      String? capturedGenre;
      String? capturedCountry;
      int? capturedBitrate;
      final controller = PlayerController(
        onScanRadioStations:
            ({
              String? genre,
              String? country,
              int? bitrate,
              int limit = 25,
            }) async {
              capturedGenre = genre;
              capturedCountry = country;
              capturedBitrate = bitrate;
              return const [];
            },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(RadioScreen(controller: controller)));
      await tester.pumpAndSettle();

      // The three scan filter fields are rendered in order:
      // genre, country, bitrate.
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(3));

      await tester.enterText(fields.at(0), 'jazz');
      await tester.enterText(fields.at(1), 'us');
      await tester.enterText(fields.at(2), '128');

      await tester.tap(find.byKey(const Key('radio_scan_btn')));
      await tester.pumpAndSettle();

      expect(capturedGenre, 'jazz');
      expect(capturedCountry, 'us');
      expect(capturedBitrate, 128);
    },
  );

  testWidgets('blank filter values are normalized to null before scanning', (
    tester,
  ) async {
    String? capturedGenre;
    int? capturedBitrate;
    final controller = PlayerController(
      onScanRadioStations:
          ({
            String? genre,
            String? country,
            int? bitrate,
            int limit = 25,
          }) async {
            capturedGenre = genre;
            capturedBitrate = bitrate;
            return const [];
          },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(RadioScreen(controller: controller)));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));

    await tester.enterText(fields.at(0), '   ');
    await tester.enterText(fields.at(2), 'not-a-number');

    await tester.tap(find.byKey(const Key('radio_scan_btn')));
    await tester.pumpAndSettle();

    expect(capturedGenre, isNull);
    expect(capturedBitrate, isNull);
  });

  testWidgets('scan failure surfaces an error message in the UI', (
    tester,
  ) async {
    final controller = PlayerController(
      onScanRadioStations:
          ({
            String? genre,
            String? country,
            int? bitrate,
            int limit = 25,
          }) async {
            throw Exception('radio directory unreachable');
          },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(RadioScreen(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('radio_scan_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('radio_scan_error')), findsOneWidget);
    expect(find.textContaining('radio directory unreachable'), findsOneWidget);
  });
}
