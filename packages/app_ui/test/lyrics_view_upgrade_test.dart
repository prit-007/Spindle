import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/lyrics_share_dialog.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';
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

LyricsPayload get _lyrics => LyricsPayload(
      lines: const [
        LyricLine(start: Duration(seconds: 1), text: 'First verse line'),
        LyricLine(start: Duration(seconds: 4), text: 'Second verse line'),
        LyricLine(start: Duration(seconds: 7), text: 'Third verse line'),
      ],
      source: 'lrclib',
    );

void main() {
  testWidgets('KaraokeSquircle is the active-line highlight container', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(LyricsView(lyrics: _lyrics, position: const Duration(seconds: 4))),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Exactly one squircle exists and it wraps only the active line.
    expect(find.byType(KaraokeSquircle), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Second verse line'),
        matching: find.byType(KaraokeSquircle),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.text('First verse line'),
        matching: find.byType(KaraokeSquircle),
      ),
      findsNothing,
    );

    // Smooth continuous-corner (superellipse) geometry tinted with the
    // theme primary.
    final squircle = tester.widget<KaraokeSquircle>(
      find.byType(KaraokeSquircle),
    );
    final primary =
        FTheme.of(tester.element(find.byType(KaraokeSquircle))).colors.primary;
    expect(squircle.active, isTrue);
    expect(squircle.color, primary);

    // The squircle's own DecoratedBox is visited before any decorations
    // belonging to its children (depth-first, pre-order).
    final decoration = tester
        .widget<DecoratedBox>(
          find
              .descendant(
                of: find.byType(KaraokeSquircle),
                matching: find.byType(DecoratedBox),
              )
              .first,
        )
        .decoration;
    expect(decoration, isA<ShapeDecoration>());
    expect(
      (decoration as ShapeDecoration).shape,
      isA<RoundedSuperellipseBorder>(),
    );
  });

  testWidgets('LyricsSkeleton renders while lyrics are being fetched', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const LyricsView(
          lyrics: null,
          position: Duration.zero,
          isLoading: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(LyricsSkeleton), findsOneWidget);
    expect(find.byType(SkeletonBox), findsNWidgets(4));
    // The legacy pulsing squircle is no longer the fetch-loading state.
    expect(find.byType(LyricsSquircleLoader), findsNothing);
    expect(find.text('Loading lyrics'), findsNothing);
  });

  testWidgets('Share button opens LyricsShareDialog with displayed lyrics', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        LyricsView(
          lyrics: _lyrics,
          position: const Duration(seconds: 4),
          initialTitle: 'Test Track',
          initialArtist: 'Test Artist',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('lyrics_share_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('lyrics_share_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(LyricsShareDialog), findsOneWidget);
    expect(find.text('Test Track'), findsOneWidget);
    expect(find.text('Test Artist'), findsOneWidget);

    // Done dismisses the dialog again.
    await tester.tap(find.byKey(const Key('close_lyrics_share_dialog')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LyricsShareDialog), findsNothing);
  });
}
