import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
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

  testWidgets(
    'RadioScreen auto-scans on mount, supports manual station playback, and scans custom directory URLs',
    (tester) async {
      var autoScanCalls = 0;
      Uri? customScannedUrl;
      final controller = PlayerController(
        onScanRadioStations:
            ({
              String? genre,
              String? country,
              int? bitrate,
              int limit = 25,
            }) async {
              autoScanCalls++;
              return [
                Track(
                  id: 'https://ice1.somafm.com/groovesalad-128-mp3',
                  sourceId: 'somafm',
                  title: 'Groove Salad',
                  artist: 'SomaFM',
                  genre: 'ambient',
                  bitrate: 128,
                  uri: Uri.parse('https://ice1.somafm.com/groovesalad-128-mp3'),
                  isLiveStream: true,
                ),
              ];
            },
        onScanCustomRadioUrl: (url) async {
          customScannedUrl = url;
          return [
            Track(
              id: 'https://custom.example.org/lofi.mp3',
              sourceId: 'custom_radio_custom.example.org',
              title: 'Custom Lo-Fi',
              artist: 'Custom FM',
              bitrate: 192,
              uri: Uri.parse('https://custom.example.org/lofi.mp3'),
              isLiveStream: true,
            ),
          ];
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(RadioScreen(controller: controller)));
      await tester.pumpAndSettle();

      // Auto-scan ran on mount and showed Groove Salad
      expect(autoScanCalls, 1);
      expect(find.text('Groove Salad'), findsOneWidget);

      // Open Manual Entry panel and add a custom scan source URL
      await tester.tap(find.byKey(const Key('radio_add_manual_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('radio_manual_scan_url_field')),
          matching: find.byType(TextField),
        ),
        'https://custom.example.org/stations.m3u',
      );
      await tester.tap(find.byKey(const Key('radio_manual_add_source_btn')));
      await tester.pumpAndSettle();

      expect(
        customScannedUrl?.toString(),
        'https://custom.example.org/stations.m3u',
      );
      await tester.scrollUntilVisible(
        find.text('Custom Lo-Fi'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Custom Lo-Fi'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('radio_manual_name_field')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );

      // Add a manual station and auto-play it -> ON AIR banner appears
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('radio_manual_name_field')),
          matching: find.byType(TextField),
        ),
        'My Manual FM',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('radio_manual_url_field')),
          matching: find.byType(TextField),
        ),
        'https://manual.example.org/live.mp3',
      );
      await tester.ensureVisible(
        find.byKey(const Key('radio_manual_add_station_btn')),
      );
      await tester.tap(find.byKey(const Key('radio_manual_add_station_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('radio_on_air_banner')), findsOneWidget);
      expect(controller.currentTrack?.title, 'My Manual FM');
      expect(controller.currentTrack?.isLiveStream, isTrue);
    },
  );

  testWidgets(
    'RadioScreen region selector forwards country code (e.g. India -> in)',
    (tester) async {
      String? capturedCountry;
      final controller = PlayerController(
        onScanRadioStations:
            ({
              String? genre,
              String? country,
              int? bitrate,
              int limit = 25,
            }) async {
              capturedCountry = country;
              return const [];
            },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(RadioScreen(controller: controller)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('radio_region_in')));
      await tester.pumpAndSettle();

      expect(capturedCountry, 'in');
    },
  );
}
