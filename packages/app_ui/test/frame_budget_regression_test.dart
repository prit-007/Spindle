import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/widgets/karaoke_lyric_line.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

class _BuildCounter extends StatelessWidget {
  const _BuildCounter({required this.onBuild, required this.child});

  final VoidCallback onBuild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return child;
  }
}

void main() {
  testWidgets(
    '60-frame playback ticks cause zero unexpected rebuilds of HomeView, LibraryView, and LyricsView',
    (tester) async {
      final tracks = [
        Track(
          id: 't1',
          title: 'Midnight Vinyl',
          artist: 'A.R. Rahman',
          album: 'Studio Sessions',
          duration: const Duration(minutes: 4),
          uri: Uri.parse('file:///music/t1.flac'),
        ),
        Track(
          id: 't2',
          title: 'Paper Sleeve',
          artist: 'Nils Frahm',
          album: 'Spaces',
          duration: const Duration(minutes: 5),
          uri: Uri.parse('file:///music/t2.opus'),
        ),
      ];

      final controller = PlayerController(libraryTracks: tracks);
      await controller.playTracks(tracks, startIndex: 0);
      addTearDown(controller.dispose);

      final posNotifier = ValueNotifier<Duration>(const Duration(seconds: 1));
      final fractionNotifier = ValueNotifier<double>(0.01);
      addTearDown(posNotifier.dispose);
      addTearDown(fractionNotifier.dispose);

      const lyrics = LyricsPayload(
        hasWordSync: true,
        lines: [
          LyricLine(
            start: Duration(seconds: 1),
            end: Duration(seconds: 5),
            text: 'Hello world',
            words: [
              LyricWord(
                start: Duration(seconds: 1),
                end: Duration(seconds: 3),
                text: 'Hello',
              ),
              LyricWord(
                start: Duration(seconds: 3),
                end: Duration(seconds: 5),
                text: 'world',
              ),
            ],
          ),
        ],
      );

      var homeBuilds = 0;
      var libraryBuilds = 0;
      var lyricsBuilds = 0;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1280, 800),
            disableAnimations: true,
          ),
          child: FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                width: 1280,
                height: 800,
                child: Column(
                  children: [
                    Expanded(
                      child: _BuildCounter(
                        onBuild: () => homeBuilds++,
                        child: HomeView(
                          controller: controller,
                          onOpenAlbum: (_, _, [_]) {},
                        ),
                      ),
                    ),
                    Expanded(
                      child: _BuildCounter(
                        onBuild: () => libraryBuilds++,
                        child: LibraryView(controller: controller),
                      ),
                    ),
                    Expanded(
                      child: _BuildCounter(
                        onBuild: () => lyricsBuilds++,
                        child: LyricsView(
                          lyrics: lyrics,
                          position: posNotifier.value,
                          positionListenable: posNotifier,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 32,
                      child: SquigglySeekbar(
                        progressListenable: fractionNotifier,
                        duration: const Duration(minutes: 4),
                        isPlaying: true,
                        color: const Color(0xFFF59E0B),
                      ),
                    ),
                    KaraokeLyricLine(
                      line: lyrics.lines.first,
                      isActive: true,
                      positionListenable: posNotifier,
                      fontSize: 22,
                      displayMode: LyricsDisplayMode.original,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final initialHomeBuilds = homeBuilds;
      final initialLibraryBuilds = libraryBuilds;
      final initialLyricsBuilds = lyricsBuilds;

      // Pump 60 frames of playback position updates.
      for (var frame = 1; frame <= 60; frame++) {
        posNotifier.value = Duration(milliseconds: 1000 + frame * 16);
        fractionNotifier.value = (frame / 1000.0).clamp(0.0, 1.0);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();

      expect(homeBuilds, initialHomeBuilds);
      expect(libraryBuilds, initialLibraryBuilds);
      expect(lyricsBuilds, initialLyricsBuilds);
    },
  );
}
