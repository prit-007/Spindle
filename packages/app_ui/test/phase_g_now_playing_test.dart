import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/signal_path_graph.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrapWithTheme(
  Widget child, {
  PlayerThemePreset preset = PlayerThemePreset.metrolist,
  double textScale = 1.0,
}) {
  final theme = buildStudioDarkTheme(touch: false, preset: preset);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    builder: (context, _) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'G1: 360dp mobile NowPlayingView with lyrics open at 200% text scale keeps transport visible',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(NowPlayingView(controller: controller), textScale: 2.0),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_lyrics_sheet')));
      await tester.pumpAndSettle();

      expect(find.byType(LyricsView), findsOneWidget);
      expect(find.byType(WaveformSeekbar), findsOneWidget);
      expect(
        find.byKey(const Key('play_pause_morph_container')),
        findsOneWidget,
      );

      // Transport sits below LyricsView without overlapping
      final lyricsRect = tester.getRect(find.byType(LyricsView));
      final waveformRect = tester.getRect(find.byType(WaveformSeekbar));
      expect(waveformRect.top, greaterThanOrEqualTo(lyricsRect.bottom - 1));

      await tester.tap(find.byKey(const Key('close_bottom_sheet')));
      await tester.pumpAndSettle();
      expect(find.byType(LyricsView), findsNothing);
    },
  );

  testWidgets(
    'G2: SignalPathGraph is absent from main NowPlaying body and present in Info tab',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(NowPlayingView(controller: controller)),
      );
      await tester.pumpAndSettle();

      // Default tab is Lyrics -> SignalPathGraph absent from main body
      expect(find.byType(SignalPathGraph), findsNothing);

      // Switch to Info tab -> SignalPathGraph present
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(find.byType(SignalPathGraph), findsOneWidget);
    },
  );

  testWidgets(
    'G3/G5: LyricsView segmented mode reflects available supplements, persists globally, and Sync button opens offset bar',
    (tester) async {
      var mode = LyricsDisplayMode.original;
      var offset = Duration.zero;

      // 1. Original-only lyrics -> segmented control hidden
      const originalOnly = LyricsPayload(
        source: 'lrclib',
        lines: [LyricLine(start: Duration(seconds: 1), text: 'Hello world')],
      );
      await tester.pumpWidget(
        _wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) => LyricsView(
              lyrics: originalOnly,
              position: const Duration(seconds: 2),
              offset: offset,
              displayMode: mode,
              onDisplayModeChanged: (m) => setState(() => mode = m),
              onNudgeOffset: (d) => setState(() => offset += d),
              onResetOffset: () => setState(() => offset = Duration.zero),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const Key('lyrics_display_mode_segmented')),
        findsNothing,
      );

      // 2. Sync button opens offset bar and nudges/resets
      await tester.tap(find.byKey(const Key('lyrics_sync_toggle')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('lyric_offset_plus')), findsOneWidget);
      await tester.tap(find.byKey(const Key('lyric_offset_plus')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(offset, const Duration(milliseconds: 100));
      await tester.tap(find.text('Sync +0.1s').last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(offset, Duration.zero);

      // 3. Romanized-only supplement -> shows Original + Romanized, hides Translated
      const romanizedOnly = LyricsPayload(
        source: 'lrclib',
        lines: [
          LyricLine(
            start: Duration(seconds: 1),
            text: 'कबीरा',
            romanized: 'Kabira',
          ),
        ],
      );
      await tester.pumpWidget(
        _wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) => LyricsView(
              lyrics: romanizedOnly,
              position: const Duration(seconds: 2),
              offset: offset,
              displayMode: mode,
              onDisplayModeChanged: (m) => setState(() => mode = m),
              onNudgeOffset: (d) => setState(() => offset += d),
              onResetOffset: () => setState(() => offset = Duration.zero),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const Key('lyrics_display_mode_segmented')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('lyrics_mode_original')), findsOneWidget);
      expect(find.byKey(const Key('lyrics_mode_romanized')), findsOneWidget);
      expect(find.byKey(const Key('lyrics_mode_translated')), findsNothing);

      await tester.tap(find.byKey(const Key('lyrics_mode_romanized')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(mode, LyricsDisplayMode.romanized);

      // 4. Global persistence on PlayerController does not reset playback position
      final controller = PlayerController();
      addTearDown(controller.dispose);
      await controller.seek(const Duration(seconds: 42));
      controller.setLyricsDisplayMode(LyricsDisplayMode.translated);
      expect(controller.lyricsDisplayMode, LyricsDisplayMode.translated);
      expect(controller.playback.position, const Duration(seconds: 42));
    },
  );

  test('G4: NowPlayingPalette.inactiveLyricColor meets >= 4.5:1 contrast for all presets', () {
    final metrolist = buildStudioDarkTheme(
      touch: false,
      preset: PlayerThemePreset.metrolist,
    ).colors;
    final walkman = buildStudioDarkTheme(
      touch: false,
      preset: PlayerThemePreset.walkmanRetro,
    ).colors;
    for (final colors in [metrolist, walkman]) {
      for (final raw in [
        colors.primary,
        const Color(0xFFEC4899),
        const Color(0xFF38BDF8),
        const Color(0xFFF59E0B),
      ]) {
        final tint = NowPlayingPalette.resolveTint(raw);
        final backdrop = NowPlayingPalette.effectiveBackdrop(
          colors.background,
          tint,
        );
        final inactive = NowPlayingPalette.inactiveLyricColor(
          colors.background,
          tint,
          preferred: colors.mutedForeground,
        );
        expect(
          NowPlayingPalette.contrastRatio(inactive, backdrop),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  testWidgets(
    'G6: PerformanceMonitor low-end defaults are off; Settings motion switches toggle controller flags',
    (tester) async {
      final lowEnd = PlayerController(isLowEndDevice: true);
      addTearDown(lowEnd.dispose);
      expect(lowEnd.animatedBackgroundEnabled, isFalse);
      expect(lowEnd.spectrumEnabled, isFalse);
      expect(lowEnd.breathingArtworkEnabled, isFalse);

      final standard = PlayerController(isLowEndDevice: false);
      addTearDown(standard.dispose);
      expect(standard.animatedBackgroundEnabled, isTrue);
      expect(standard.spectrumEnabled, isTrue);
      expect(standard.breathingArtworkEnabled, isTrue);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapWithTheme(SettingsView(controller: standard)),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('motion_breathing_artwork_switch')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('motion_animated_background_switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('motion_animated_background_switch')),
      );
      await tester.ensureVisible(
        find.byKey(const Key('motion_spectrum_switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('motion_spectrum_switch')));
      await tester.ensureVisible(
        find.byKey(const Key('motion_breathing_artwork_switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('motion_breathing_artwork_switch')),
      );
      await tester.pumpAndSettle();

      expect(standard.animatedBackgroundEnabled, isFalse);
      expect(standard.spectrumEnabled, isFalse);
      expect(standard.breathingArtworkEnabled, isFalse);
    },
  );
}
