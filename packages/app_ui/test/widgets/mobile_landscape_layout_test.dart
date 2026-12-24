import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/shell/adaptive_shell.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/picture_disc_stage.dart';
import 'package:app_ui/src/widgets/up_next_queue_sheet.dart';

Widget _wrapLandscape(
  Widget child, {
  EdgeInsets padding = const EdgeInsets.only(left: 44, bottom: 20),
}) {
  final theme = buildStudioDarkTheme(touch: true);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(padding: padding),
      child: FTheme(data: theme, child: inner!),
    ),
    home: child,
  );
}

List<Track> _sampleTracks() => [
  Track(
    id: 't1',
    sourceId: 'local',
    title: 'Midnight Vinyl Session',
    artist: 'The Analog Quartet',
    album: 'Warm Grooves',
    duration: const Duration(minutes: 3, seconds: 42),
    uri: Uri.parse('file:///music/t1.flac'),
    format: 'FLAC',
    sampleRate: 96000,
  ),
  Track(
    id: 't2',
    sourceId: 'local',
    title: 'Neon Highway',
    artist: 'Synthwave Collective',
    album: 'Night Drive',
    duration: const Duration(minutes: 4, seconds: 10),
    uri: Uri.parse('file:///music/t2.mp3'),
    format: 'MP3',
    bitrate: 320,
  ),
  Track(
    id: 'r1',
    sourceId: 'radio',
    title: 'SomaFM Groove Salad',
    artist: 'Ambient Downtempo — Live',
    duration: Duration.zero,
    uri: Uri.parse('https://ice1.somafm.com/groovesalad-128-mp3'),
    isLiveStream: true,
    format: 'MP3',
    bitrate: 128,
  ),
];

void main() {
  test('consoleLayoutClassFor distinguishes compactLandscape from desktop', () {
    expect(
      consoleLayoutClassFor(const Size(390, 844)),
      ConsoleLayoutClass.compactPortrait,
    );
    expect(
      consoleLayoutClassFor(const Size(844, 390)),
      ConsoleLayoutClass.compactLandscape,
    );
    expect(
      consoleLayoutClassFor(const Size(915, 412)),
      ConsoleLayoutClass.compactLandscape,
    );
    expect(
      consoleLayoutClassFor(const Size(780, 360)),
      ConsoleLayoutClass.compactLandscape,
    );
    expect(
      consoleLayoutClassFor(const Size(1024, 768)),
      ConsoleLayoutClass.tablet,
    );
    expect(
      consoleLayoutClassFor(const Size(1280, 800)),
      ConsoleLayoutClass.desktop,
    );
  });

  for (final viewport in const [
    Size(844, 390),
    Size(915, 412),
    Size(780, 360),
  ]) {
    testWidgets(
      'AdaptiveShell and MiniPlayer use compact landscape rail at $viewport',
      (tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = PlayerController();
        addTearDown(controller.dispose);
        final tracks = _sampleTracks();
        controller.setLibraryTracks(tracks);
        await controller.playTracks(tracks);

        await tester.pumpWidget(
          _wrapLandscape(AdaptiveShell(controller: controller)),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byKey(const Key('compact_landscape_nav_rail')),
          findsOneWidget,
        );
        expect(find.byType(FBottomNavigationBar), findsNothing);
        expect(find.byType(FSidebar), findsNothing);

        final miniRect = tester.getRect(find.byKey(const Key('mini_player')));
        expect(miniRect.height, lessThanOrEqualTo(56));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('NowPlayingView renders side-by-side dual deck at $viewport', (
      tester,
    ) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      final tracks = _sampleTracks();
      controller.setLibraryTracks(tracks);
      await controller.playTracks(tracks);

      await tester.pumpWidget(
        _wrapLandscape(NowPlayingView(controller: controller)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byKey(const Key('now_playing_compact_landscape_deck')),
        findsOneWidget,
      );
      final discRect = tester.getRect(find.byType(PictureDiscStage));
      final rightDeckRect = tester.getRect(
        find.byKey(const Key('now_playing_compact_right_deck')),
      );
      expect(discRect.right, lessThanOrEqualTo(rightDeckRect.left + 1));

      // Switch to Karaoke tab
      await tester.tap(find.byKey(const Key('landscape_mode_1')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(LyricsView), findsOneWidget);

      // Switch to Up Next tab
      await tester.tap(find.byKey(const Key('landscape_mode_2')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(UpNextQueueBody), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'HomeView, LibraryView, RadioScreen, and LyricsShareDialog fit 780x360',
    (tester) async {
      tester.view.physicalSize = const Size(780, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      final tracks = _sampleTracks();
      controller.setLibraryTracks(tracks);
      await controller.playTracks([tracks[2]]); // Live radio track active

      await tester.pumpWidget(
        _wrapLandscape(
          HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {}),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _wrapLandscape(LibraryView(controller: controller)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _wrapLandscape(RadioScreen(controller: controller)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('radio_on_air_banner')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _wrapLandscape(
          LyricsShareDialog(
            track: tracks[0],
            lines: const ['Line one', 'Line two'],
            accentColor: const Color(0xFFD4A853),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginsView uses single column in mobile compactLandscape (844x390)',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        pluginsProvider: () => [
          for (var i = 0; i < 4; i++)
            (
              manifest: PluginManifest(
                id: 'p$i',
                name: 'Plugin $i',
                version: '1.0.0',
                author: 'Dev',
                capabilities: const {PluginCapability.audioSource},
              ),
              enabled: true,
            ),
        ],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapLandscape(PluginsView(controller: controller)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(GridView), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
