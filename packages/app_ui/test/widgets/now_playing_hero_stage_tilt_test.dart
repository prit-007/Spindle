import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  Widget wrap(Widget child) => Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: child,
        ),
      );

  testWidgets(
    'NowPlayingHeroStage renders sleeve tilt and specular sheen painter',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          NowPlayingHeroStage(
            sourceId: 'local',
            trackId: 'test_track',
            artworkUri: Uri.parse('https://example.com/art.jpg'),
            size: 200,
            isPlaying: true,
            accentColor: const Color(0xFF0000FF),
            spectrumBuilder: (context) => const SizedBox(),
            deckBuilder: (context) => const SizedBox(),
            onJumpSeconds: (seconds) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Should render the hero stage
      expect(find.byType(NowPlayingHeroStage), findsOneWidget);

      // Should have specular sheen painter for the 3D sleeve effect
      expect(find.byType(CustomPaint), findsOneWidget);

      // Should render shared artwork hero
      expect(find.byType(SharedArtworkHero), findsOneWidget);
    },
  );

  testWidgets(
    'NowPlayingHeroStage renders with tilt-enabled CustomPaint sheen',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          NowPlayingHeroStage(
            sourceId: 'local',
            trackId: 'test_track',
            artworkUri: Uri.parse('https://example.com/art.jpg'),
            size: 200,
            isPlaying: false,
            accentColor: const Color(0xFF0000FF),
            spectrumBuilder: (context) => const SizedBox(),
            deckBuilder: (context) => const SizedBox(),
            onJumpSeconds: (seconds) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify the stage renders with CustomPaint sheen
      expect(find.byType(CustomPaint), findsOneWidget);

      // Stage should not throw when rebuilding
      await tester.pumpAndSettle();
    },
  );
}
