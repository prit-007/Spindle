import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/karaoke_lyric_line.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/morphing_squircle_indicator.dart';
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
    home: SizedBox(width: 400, height: 600, child: child),
  );
}

void main() {
  testWidgets(
    'MorphingSquircleIndicator renders on intro (>3s) and interlude (>3.5s) gaps, and skips short gaps',
    (tester) async {
      final lyrics = LyricsPayload(
        lines: const [
          LyricLine(
            start: Duration(seconds: 5),
            end: Duration(seconds: 8),
            text: 'Line one',
          ),
          LyricLine(
            start: Duration(seconds: 15),
            end: Duration(seconds: 18),
            text: 'Line two after interlude',
          ),
          LyricLine(
            start: Duration(seconds: 20),
            end: Duration(seconds: 23),
            text: 'Line three short gap',
          ),
        ],
      );

      // Intro gap (2s < 5s)
      await tester.pumpWidget(
        _wrap(LyricsView(lyrics: lyrics, position: const Duration(seconds: 2))),
      );
      expect(find.byType(MorphingSquircleIndicator), findsOneWidget);

      // Mid-song interlude gap (11s between 8s and 15s = 7s > 3.5s)
      await tester.pumpWidget(
        _wrap(
          LyricsView(lyrics: lyrics, position: const Duration(seconds: 11)),
        ),
      );
      expect(find.byKey(const ValueKey('interlude_0')), findsOneWidget);

      // Short gap (19s between 18s and 20s = 2s <= 3.5s) -> no interlude widget
      await tester.pumpWidget(
        _wrap(
          LyricsView(lyrics: lyrics, position: const Duration(seconds: 19)),
        ),
      );
      expect(find.byKey(const ValueKey('interlude_1')), findsNothing);
    },
  );

  testWidgets(
    'KaraokeLyricLine renders word-by-word sweep preserving spaces and aligned supplements',
    (tester) async {
      final lyrics = LyricsPayload(
        hasWordSync: true,
        displayMode: LyricsDisplayMode.withSupplements,
        lines: const [
          LyricLine(
            start: Duration(seconds: 1),
            end: Duration(seconds: 5),
            text: 'Hello world',
            romanized: 'he-lo werld',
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

      await tester.pumpWidget(
        _wrap(
          LyricsView(
            lyrics: lyrics,
            position: const Duration(seconds: 2),
            displayMode: LyricsDisplayMode.withSupplements,
          ),
        ),
      );

      expect(find.byType(KaraokeLyricLine), findsOneWidget);
      // Preserved trailing space on first word and aligned romanization below.
      expect(find.text('Hello '), findsOneWidget);
      expect(find.text('world'), findsOneWidget);
      expect(find.text('he-lo werld'), findsOneWidget);
    },
  );

  testWidgets(
    'Manual scroll pauses auto-sync and displays Resume Sync pill until tapped',
    (tester) async {
      final lyrics = LyricsPayload(
        lines: List<LyricLine>.generate(
          25,
          (i) => LyricLine(
            start: Duration(seconds: i * 4),
            end: Duration(seconds: i * 4 + 3),
            text: 'Lyric line $i for testing scroll',
          ),
        ),
      );

      await tester.pumpWidget(
        _wrap(LyricsView(lyrics: lyrics, position: const Duration(seconds: 4))),
      );
      await tester.pump();

      expect(find.byKey(const Key('lyrics_resume_sync_btn')), findsNothing);

      // Drag the lyrics list manually
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pump();

      expect(find.byKey(const Key('lyrics_resume_sync_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('lyrics_resume_sync_btn')));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const Key('lyrics_resume_sync_btn')), findsNothing);
    },
  );
}
