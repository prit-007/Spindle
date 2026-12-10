import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

void main() {
  testWidgets(
    'renders multilingual lyrics with RTL for Arabic/Urdu and LTR for Devanagari/CJK',
    (tester) async {
      final lyrics = LyricsPayload(
        lines: const [
          LyricLine(start: Duration(seconds: 1), text: 'जान से गुज़रते हैं'),
          LyricLine(start: Duration(seconds: 4), text: 'جان سے گزرتے ہیں'),
          LyricLine(start: Duration(seconds: 7), text: '夜に駆ける'),
          LyricLine(start: Duration(seconds: 10), text: '밤양갱'),
        ],
        source: 'lrclib',
      );

      Duration? soughtTo;
      await tester.pumpWidget(
        _wrap(
          LyricsView(
            lyrics: lyrics,
            position: const Duration(seconds: 4),
            onSeekToLine: (d) => soughtTo = d,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final rtlText = tester.widget<Text>(find.text('جان سے گزرتے ہیں'));
      expect(rtlText.textDirection, TextDirection.rtl);

      final devanagariText = tester.widget<Text>(find.text('जान से गुज़रते हैं'));
      expect(devanagariText.textDirection, TextDirection.ltr);

      await tester.tap(find.text('夜に駆ける'));
      expect(soughtTo, const Duration(seconds: 7));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows pulsing squircle loader during intro music break', (
    tester,
  ) async {
    final lyrics = LyricsPayload(
      lines: const [
        LyricLine(start: Duration(seconds: 10), text: 'First sung line'),
      ],
      source: 'lrclib',
    );

    await tester.pumpWidget(
      _wrap(
        LyricsView(
          lyrics: lyrics,
          position: const Duration(seconds: 2),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(LyricsSquircleLoader), findsOneWidget);
  });

  testWidgets('renders gradient fade edges and lyric offset nudge controls', (
    tester,
  ) async {
    final lyrics = LyricsPayload(
      lines: const [
        LyricLine(start: Duration(seconds: 1), text: 'Line one'),
        LyricLine(start: Duration(seconds: 4), text: 'Line two'),
      ],
      source: 'lrclib',
    );

    var offset = Duration.zero;
    await tester.pumpWidget(
      _wrap(
        LyricsView(
          lyrics: lyrics,
          position: const Duration(seconds: 2),
          offset: offset,
          onNudgeOffset: (delta) => offset += delta,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('lyrics_fade_top')), findsOneWidget);
    expect(find.byKey(const Key('lyrics_fade_bottom')), findsOneWidget);
    expect(find.byKey(const Key('lyrics_sync_toggle')), findsOneWidget);
    expect(find.byKey(const Key('lyric_offset_minus')), findsNothing);
    expect(find.byKey(const Key('lyric_offset_plus')), findsNothing);

    await tester.tap(find.byKey(const Key('lyrics_sync_toggle')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('lyric_offset_minus')), findsOneWidget);
    expect(find.byKey(const Key('lyric_offset_plus')), findsOneWidget);

    await tester.tap(find.byKey(const Key('lyric_offset_plus')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(offset, const Duration(milliseconds: 100));

    // When offset is non-zero, controls remain visible on mount.
    await tester.pumpWidget(
      _wrap(
        LyricsView(
          lyrics: lyrics,
          position: const Duration(seconds: 2),
          offset: offset,
          onNudgeOffset: (delta) => offset += delta,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('lyric_offset_minus')), findsOneWidget);
  });
}
