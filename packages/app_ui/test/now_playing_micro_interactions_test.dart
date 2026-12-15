import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/playback_seek_preview.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/ambient_backdrop.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets(
    'TrackArtwork enables gaplessPlayback for file and network URIs',
    (tester) async {
      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TrackArtwork(
              uri: Uri.parse('file:///tmp/nonexistent_cover.png'),
              size: 64,
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.gaplessPlayback, isTrue);
    },
  );

  testWidgets(
    'NowPlayingView play/pause button morphs corner radius between rounded square and circle',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final track = Track(
        id: 't1',
        title: 'Night Drive',
        artist: 'Kavinsky',
        album: 'OutRun',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///night.flac'),
      );
      final controller = PlayerController(tracks: [track]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: NowPlayingView(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pausedBox = tester.widget<AnimatedContainer>(
        find.byKey(const Key('play_pause_morph_container')),
      );
      expect(pausedBox.duration, const Duration(milliseconds: 90));
      final pausedRadius =
          ((pausedBox.decoration! as BoxDecoration).borderRadius!
                  as BorderRadius)
              .topLeft
              .x;

      await controller.togglePlay();
      await tester.pump(const Duration(milliseconds: 120));

      final playingBox = tester.widget<AnimatedContainer>(
        find.byKey(const Key('play_pause_morph_container')),
      );
      final playingRadius =
          ((playingBox.decoration! as BoxDecoration).borderRadius!
                  as BorderRadius)
              .topLeft
              .x;
      expect(playingRadius, greaterThan(pausedRadius));
    },
  );

  test('nextSeekMultiplier ramps up for rapid same-direction seeks and resets otherwise', () {
    final t0 = DateTime(2026, 1, 1, 12, 0, 0);
    expect(
      nextSeekMultiplier(
        currentMultiplier: 1,
        lastDirection: 1,
        nextDirection: 1,
        lastTapAt: t0,
        now: t0.add(const Duration(milliseconds: 400)),
      ),
      2,
    );
    expect(
      nextSeekMultiplier(
        currentMultiplier: 4,
        lastDirection: 1,
        nextDirection: 1,
        lastTapAt: t0,
        now: t0.add(const Duration(milliseconds: 400)),
      ),
      4,
    );
    expect(
      nextSeekMultiplier(
        currentMultiplier: 2,
        lastDirection: 1,
        nextDirection: -1,
        lastTapAt: t0,
        now: t0.add(const Duration(milliseconds: 400)),
      ),
      1,
    );
    expect(
      nextSeekMultiplier(
        currentMultiplier: 2,
        lastDirection: 1,
        nextDirection: 1,
        lastTapAt: t0,
        now: t0.add(const Duration(seconds: 2)),
      ),
      1,
    );
  });

  testWidgets('AmbientBackdrop shifts mesh phase when scrubPreview updates', (
    tester,
  ) async {
    final preview = PlaybackSeekPreview();
    addTearDown(preview.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AmbientBackdrop(
          tint: const Color(0xFF3B82F6),
          baseColor: const Color(0xFF0B0B0D),
          scrubPreview: preview,
          trackDuration: const Duration(minutes: 2),
        ),
      ),
    );

    CustomPaint paintWidget() => tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MeshBackdropPainter,
      ),
    );

    final initialPhase = (paintWidget().painter! as MeshBackdropPainter).phase;

    preview.begin(const Duration(minutes: 1));
    await tester.pump();

    final scrubbedPhase = (paintWidget().painter! as MeshBackdropPainter).phase;
    expect(scrubbedPhase, greaterThan(initialPhase));
  });

  testWidgets('WaveformSeekbar forwards bufferedFraction to WaveformPainter', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: WaveformSeekbar(
          peaks: const [0.2, 0.5, 0.8, 0.4],
          progress: 0.25,
          bufferedFraction: 0.75,
          color: const Color(0x44FFFFFF),
          playedColor: const Color(0xFF3B82F6),
        ),
      ),
    );

    final painter =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is WaveformPainter,
                  ),
                )
                .painter!
            as WaveformPainter;
    expect(painter.bufferedFraction, 0.75);
  });
}
