import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  test('computeLyricsContrastScrimAlpha guarantees WCAG 4.5:1 contrast', () {
    // White text on deep dark canvas already meets >= 4.5:1 -> scrim alpha 0.
    expect(
      computeLyricsContrastScrimAlpha(
        textColor: const Color(0xFFFFFFFF),
        backgrounds: const [Color(0xFF0A0B0E)],
      ),
      0.0,
    );

    // White text on bright pastel cream needs a dark scrim to reach >= 4.5:1.
    final alpha = computeLyricsContrastScrimAlpha(
      textColor: const Color(0xFFFFFFFF),
      backgrounds: const [Color(0xFFE8D8C8)],
    );
    expect(alpha, greaterThan(0.45));
    expect(alpha, lessThanOrEqualTo(1.0));
  });

  testWidgets(
    'LyricsContrastScrim renders without BackdropFilter or ShaderMask',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const LyricsContrastScrim(
            backgroundColors: [Color(0xFFE8D8C8), Color(0xFFD2B48C)],
            foregroundColor: Color(0xFFFFFFFF),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LyricsContrastScrim), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(ShaderMask), findsNothing);
    },
  );

  test('ExpressiveSquircleClipper builds non-empty closed paths', () {
    const clipper = ExpressiveSquircleClipper(radius: 16, smoothness: 0.6);
    final path = clipper.getClip(const Size(320, 64));
    expect(path.getBounds().width, closeTo(320, 0.5));
    expect(path.getBounds().height, closeTo(64, 0.5));
  });

  testWidgets(
    'SquigglySeekbar holds released scrub position in PlaybackSeekPreview and seeks',
    (tester) async {
      final progress = ValueNotifier<double>(0.2);
      final preview = PlaybackSeekPreview();
      addTearDown(() {
        progress.dispose();
        preview.dispose();
      });

      Duration? committed;
      await tester.pumpWidget(
        _wrap(
          Center(
            child: SizedBox(
              width: 300,
              child: SquigglySeekbar(
                progressListenable: progress,
                duration: const Duration(seconds: 100),
                color: const Color(0xFF38BDF8),
                isPlaying: true,
                seekPreview: preview,
                onSeek: (d) => committed = d,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final box = tester.getRect(find.byType(SquigglySeekbar));
      await tester.dragFrom(
        Offset(box.left + 30, box.center.dy),
        const Offset(180, 0),
      );
      await tester.pump();

      expect(committed, isNotNull);
      expect(committed!.inSeconds, greaterThan(50));
      expect(preview.isHeld, isTrue);

      // Clean up the 600ms hold timer before test disposal.
      await tester.pump(const Duration(milliseconds: 650));
      expect(preview.isHeld, isFalse);
    },
  );

  testWidgets(
    'NowPlayingView uses SquigglySeekbar for online streams without waveforms',
    (tester) async {
      final controller = PlayerController(
        tracks: const [
          Track(
            id: 'yt_1',
            sourceId: 'ytmusic',
            title: 'Stream Track',
            artist: 'Online Artist',
            duration: Duration(minutes: 3),
          ),
        ],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byType(SquigglySeekbar), findsOneWidget);
      expect(find.byType(LyricsContrastScrim), findsOneWidget);
    },
  );
}
