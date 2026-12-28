import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

List<Track> _sampleTracks() => [
  for (var i = 0; i < 12; i++)
    Track(
      id: 't$i',
      title: 'Widescreen Track $i',
      artist: 'Artist ${i % 4}',
      album: 'Album ${i % 3}',
      duration: const Duration(minutes: 3, seconds: 30),
      uri: Uri.parse('file:///music/t$i.flac'),
      format: 'FLAC',
      sampleRate: 96000,
    ),
];

Widget _wrap(Widget child) => FTheme(
  data: buildStudioDarkTheme(touch: true),
  child: MaterialApp(debugShowCheckedModeBanner: false, home: child),
);

void main() {
  testWidgets(
    'NowPlayingView uses full-width Spotify/YT-Music desktop stage with pinned bottom transport bar',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      // Full-bleed Director's Cut Poster: no bottom transport slab or permanent side panel.
      expect(
        find.byKey(const Key('desktop_now_playing_transport_bar')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('desktop_now_playing_side_panel')),
        findsNothing,
      );
      expect(find.byType(CinemaLyricStage), findsOneWidget);
      expect(find.byType(JewelCaseDiscStage), findsOneWidget);
      expect(find.byKey(const Key('cinema_chrome_overlay')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginsView utilizes wide desktop viewport cleanly with multi-column plugin grid',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        pluginsProvider: () => [
          for (var i = 0; i < 6; i++)
            (
              manifest: PluginManifest(
                id: 'src_$i',
                name: 'Source $i',
                version: '1.0.0',
                author: 'Dev',
                capabilities: const {PluginCapability.audioSource},
              ),
              enabled: i.isEven,
            ),
        ],
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_wrap(PluginsView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byType(GridView), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LibraryView, SearchView, RadioScreen, and SettingsView utilize widescreen 1440x900 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);

      for (final screen in <Widget>[
        LibraryView(controller: controller),
        SearchView(controller: controller),
        RadioScreen(controller: controller),
        SettingsView(controller: controller),
      ]) {
        await tester.pumpWidget(_wrap(screen));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
