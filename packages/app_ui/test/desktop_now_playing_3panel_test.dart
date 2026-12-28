import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'NowPlayingView centers hero stage by default on desktop (>=1200dp & >=1600dp) and opens Queue/Lyrics drawers on toggle',
    (tester) async {
      for (final size in const [Size(1440, 900), Size(1600, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;

        final tracks = [
          Track(
            id: 't1',
            title: 'Starlight',
            artist: 'Muse',
            album: 'Black Holes',
            duration: const Duration(minutes: 4),
            uri: Uri.parse('file:///music/t1.flac'),
            format: 'FLAC',
          ),
          Track(
            id: 't2',
            title: 'Knights of Cydonia',
            artist: 'Muse',
            album: 'Black Holes',
            duration: const Duration(minutes: 6),
            uri: Uri.parse('file:///music/t2.flac'),
            format: 'FLAC',
          ),
        ];
        final controller = PlayerController(libraryTracks: tracks);
        await controller.playTracks(tracks, startIndex: 0);

        await tester.pumpWidget(
          FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: MaterialApp(
              home: NowPlayingView(key: ValueKey(size), controller: controller),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        final queuePanel = find.byKey(
          const Key('desktop_now_playing_queue_panel'),
        );
        final sidePanel = find.byKey(
          const Key('desktop_now_playing_side_panel'),
        );
        final discStage = find.byType(JewelCaseDiscStage);
        final lyricStage = find.byType(CinemaLyricStage);

        // Full-bleed Director's Cut Poster: no bottom transport slab or permanent side panel.
        expect(
          find.byKey(const Key('desktop_now_playing_transport_bar')),
          findsNothing,
        );
        expect(sidePanel, findsNothing);
        expect(queuePanel, findsNothing);
        expect(discStage, findsOneWidget);
        expect(lyricStage, findsOneWidget);

        // Toggle Queue drawer open.
        await tester.tap(find.byKey(const Key('np_toggle_queue')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(queuePanel, findsOneWidget);

        // Toggle Lyrics drawer open.
        await tester.tap(find.byKey(const Key('np_toggle_lyrics')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('cinema_full_lyrics_drawer')),
          findsOneWidget,
        );

        controller.dispose();
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );
}
