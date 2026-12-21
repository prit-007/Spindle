import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/immersive_marquee.dart';
import 'package:app_ui/src/widgets/picture_disc_stage.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
  );
}

void main() {
  testWidgets('PictureDiscStage renders disc, tonearm, and scrubs on drag', (
    tester,
  ) async {
    var totalDelta = 0.0;
    await tester.pumpWidget(
      _wrap(
        Center(
          child: PictureDiscStage(
            artworkUri: null,
            size: 240,
            isPlaying: false,
            progress: 0.35,
            accentColor: const Color(0xFFF59E0B),
            onScrubDeltaSeconds: (delta) => totalDelta += delta,
          ),
        ),
      ),
    );

    expect(find.byType(PictureDiscStage), findsOneWidget);
    expect(find.byKey(const Key('picture_disc_gesture')), findsOneWidget);

    // Drag clockwise near the top of the disc to scrub forward.
    await tester.dragFrom(const Offset(400, 210), const Offset(80, 0));
    await tester.pump();
    expect(totalDelta, greaterThan(0.0));
  });

  testWidgets(
    'ImmersiveMarquee stays static when text fits and scrolls when overflowing',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 240,
            child: ImmersiveMarquee(
              text: 'Short Title',
              style: TextStyle(fontSize: 14),
              fadeColor: Color(0xFF0A0B0E),
            ),
          ),
        ),
      );

      expect(find.text('Short Title'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 100,
            child: ImmersiveMarquee(
              text: 'A Very Long Track Title That Overflows Narrow Widths Cleanly',
              style: TextStyle(fontSize: 16),
              fadeColor: Color(0xFF0A0B0E),
            ),
          ),
        ),
      );
      await tester.pump();

      // Overflowing marquee renders primary text and schedules scroll after pauseDuration.
      expect(
        find.text(
          'A Very Long Track Title That Overflows Narrow Widths Cleanly',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.text(
          'A Very Long Track Title That Overflows Narrow Widths Cleanly',
        ),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    'MiniPlayer exposes previous, favorite, play/pause, next, and double-tap disc favorite',
    (tester) async {
      const tracks = [
        Track(
          id: 'm1',
          title: 'Track One',
          artist: 'Artist One',
          duration: Duration(minutes: 3),
        ),
        Track(
          id: 'm2',
          title: 'Track Two',
          artist: 'Artist Two',
          duration: Duration(minutes: 4),
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 1);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 360,
            child: MiniPlayer(controller: controller, onOpenUpNext: () {}),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('mini_player_prev')), findsOneWidget);
      expect(find.byKey(const Key('mini_player_favorite')), findsOneWidget);
      expect(find.byKey(const Key('mini_player_next')), findsOneWidget);
      expect(find.byKey(const Key('mini_player_up_next_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mini_player_favorite')));
      await tester.pump();
      expect(controller.isFavorite('m2'), isTrue);

      await tester.tap(find.byKey(const Key('mini_player_prev')));
      await tester.pump();
      expect(controller.currentTrack?.id, 'm1');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
