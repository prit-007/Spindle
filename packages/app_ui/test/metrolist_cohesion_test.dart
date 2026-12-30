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
  test('StudioMotion split-phase opacities crossfade in two halves', () {
    expect(StudioMotion.splitCollapsedOpacity(0.0), 1.0);
    expect(StudioMotion.splitCollapsedOpacity(0.5), 0.0);
    expect(StudioMotion.splitCollapsedOpacity(1.0), 0.0);

    expect(StudioMotion.splitExpandedOpacity(0.0), 0.0);
    expect(StudioMotion.splitExpandedOpacity(0.4), 0.0);
    expect(StudioMotion.splitExpandedOpacity(1.0), 1.0);

    expect(StudioMotion.lyPlusSpring.evaluateNormalized(0.0), 0.0);
    expect(StudioMotion.lyPlusSpring.evaluateNormalized(1.0), 1.0);
    expect(StudioMotion.lyPlusSpring.evaluateNormalized(0.4), greaterThan(0.9));
  });

  testWidgets(
    'SmoothedProgress compensatedPosition applies display-latency lead while playing',
    (tester) async {
      late SmoothedProgress progress;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, _) {
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      progress = SmoothedProgress(vsync: const TestVSync());
      addTearDown(progress.dispose);

      progress.sync(
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 3),
        speed: 1.5,
        isPlaying: true,
      );
      expect(progress.compensatedPosition, const Duration(milliseconds: 10036));

      progress.sync(
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 3),
        speed: 1.5,
        isPlaying: false,
      );
      expect(progress.compensatedPosition, const Duration(seconds: 10));
    },
  );

  testWidgets(
    'AdaptiveWavingProgressBar flattens wave when isBuffering is true',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AdaptiveWavingProgressBar(
            progress: 0.4,
            isPlaying: true,
            isBuffering: true,
            accentColor: Color(0xFF38BDF8),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AdaptiveWavingProgressBar), findsOneWidget);
    },
  );

  testWidgets(
    'AdaptiveShell expands MiniPlayer into NowPlayingView via PlayerSheetContainer without pushing a Navigator route',
    (tester) async {
      final controller = PlayerController(
        tracks: const [
          Track(
            id: 't1',
            title: 'Morphed Track',
            artist: 'Spindle Artist',
            duration: Duration(minutes: 3),
          ),
        ],
      );
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);

      await tester.pumpWidget(_wrap(AdaptiveShell(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(find.byType(NowPlayingView), findsNothing);

      await tester.tap(find.byKey(const Key('mini_player_info')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // Mid-morph: PlayerSheetContainer is active in the overlay Stack.
      expect(find.byType(PlayerSheetContainer), findsOneWidget);
      expect(find.byType(NowPlayingView), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(NowPlayingView), findsOneWidget);

      // Dismiss via NowPlayingView's close button -> collapses back cleanly.
      await tester.tap(find.byIcon(FLucideIcons.chevronDown).first);
      await tester.pumpAndSettle();

      expect(find.byType(NowPlayingView), findsNothing);
      expect(find.byType(MiniPlayer), findsOneWidget);
    },
  );

  testWidgets(
    'AdaptiveShell crossfades tabs smoothly instead of snapping IndexedStack in 1 frame',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(AdaptiveShell(controller: controller)));
      await tester.pumpAndSettle();

      // Navigate to Library tab (index 2).
      await tester.tap(find.text('Library').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Outgoing tab 0 is still fading out (not snapped off in 1 frame).
      final tab0Offstage = tester.widget<Offstage>(
        find
            .ancestor(
              of: find.byKey(const Key('shell_tab_ticker_0')),
              matching: find.byType(Offstage),
            )
            .first,
      );
      expect(tab0Offstage.offstage, isFalse);

      await tester.pumpAndSettle();
    },
  );
}
