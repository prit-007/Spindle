import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

List<Track> _tracks(int count) => [
  for (var i = 0; i < count; i++)
    Track(
      id: 't$i',
      title: 'Session Song $i',
      artist: 'Artist $i',
      album: 'Album ${i % 2}',
      genre: i.isEven ? 'Indie' : 'Ambient',
      duration: i == 1 ? Duration.zero : const Duration(minutes: 3),
      uri: Uri.parse('file:///music/t$i.flac'),
    ),
];

void main() {
  testWidgets(
    'HomeView renders Listening Room shelves even with < 20 tracks on desktop',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _tracks(6));
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(
            home: HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_hero_stage')), findsOneWidget);
      expect(find.text('Recently Played'), findsOneWidget);
      expect(find.text('Recently Added'), findsOneWidget);
    },
  );

  testWidgets(
    'NowPlayingView Dislike records dislike, prompts to go to previous song, and seeks when playback.duration > 0',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = _tracks(4);
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 1);
      controller.debugSetPlayback(
        const PlaybackSnapshot(
          trackId: 't1',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 20),
          duration: Duration(minutes: 4),
        ),
      );

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(home: NowPlayingView(controller: controller)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Seekbar should be enabled on desktop even when track.duration == 0
      // because playback.duration is 4m.
      final seekbar = find.byType(WaveformSeekbar);
      expect(seekbar, findsOneWidget);
      expect(tester.widget<WaveformSeekbar>(seekbar).onSeek, isNotNull);

      // Tap Dislike button
      final dislikeBtn = find.byKey(const Key('now_playing_dislike_btn'));
      expect(dislikeBtn, findsOneWidget);
      await tester.tap(dislikeBtn);
      await tester.pump(const Duration(milliseconds: 250));

      expect(controller.isDisliked('t1'), isTrue);
      expect(find.byKey(const Key('dislike_previous_prompt')), findsOneWidget);

      await tester.tap(find.byKey(const Key('dislike_go_previous_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller.currentTrack?.id, 't0');
    },
  );
}
