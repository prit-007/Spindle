import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/mini_player.dart';
import 'package:app_ui/src/widgets/solid_play_icon.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

void main() {
  testWidgets('renders nothing when no track is loaded', (tester) async {
    final controller = PlayerController(tracks: const <Track>[]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
    await tester.pump();

    expect(find.byKey(const Key('mini_player')), findsNothing);
  });

  testWidgets(
    'mobile pill shows artwork, title, artist, play/pause and progress bar',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(tracks: PlayerController.demoLibrary);
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
      await tester.pump();

      expect(find.byKey(const Key('mini_player')), findsOneWidget);
      expect(find.byKey(const Key('mini_player_info')), findsOneWidget);
      expect(find.text('Night Drive'), findsOneWidget);
      expect(find.text('Aurora'), findsOneWidget);
      expect(find.byType(AudioEqualizerBars), findsNothing); // not playing yet

      final playPause = find.byType(SolidPlayIcon);
      expect(playPause, findsOneWidget);

      await tester.tap(playPause);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.isPlaying, isTrue);
      expect(find.byType(AudioEqualizerBars), findsNothing);
      expect(find.byIcon(FLucideIcons.pause), findsOneWidget);
    },
  );

  testWidgets('swipe left skips to next track, swipe right goes previous', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController(tracks: PlayerController.demoLibrary);
    addTearDown(controller.dispose);
    await controller.playLibraryTrack(0);
    await tester.pumpAndSettle();

    await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
    await tester.pumpAndSettle();

    final miniPlayer = find.byKey(const Key('mini_player'));
    // Swipe left (negative velocity) -> next
    await tester.fling(miniPlayer, const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.currentTrack?.title, 'Paper Light');

    // Swipe right (positive velocity) -> previous
    await tester.fling(miniPlayer, const Offset(500, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.currentTrack?.title, 'Night Drive');
  });

  testWidgets('swipe up opens now playing', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    bool opened = false;
    final controller = PlayerController(tracks: PlayerController.demoLibrary);
    addTearDown(controller.dispose);
    await controller.playLibraryTrack(0);
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _wrap(
        MiniPlayer(
          controller: controller,
          onOpenNowPlaying: (_) => opened = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final miniPlayer = find.byKey(const Key('mini_player'));
    await tester.fling(miniPlayer, const Offset(0, -500), 1000);
    await tester.pumpAndSettle();
    expect(opened, isTrue);
  });

  testWidgets(
    'desktop width shows full-width player bar with interactive seekbar',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(tracks: PlayerController.demoLibrary);
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await tester.pumpAndSettle();

      await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('desktop_player_bar')), findsOneWidget);
      expect(find.byKey(const Key('desktop_expand_button')), findsOneWidget);
      expect(find.byKey(const Key('desktop_mute_button')), findsOneWidget);
      expect(find.text('Night Drive'), findsOneWidget);
      expect(find.text('Aurora'), findsOneWidget);
    },
  );

  testWidgets(
    'mobile MiniPlayer disc uses transparent CD spindle hole and polycarbonate hub ring matching JewelCaseDiscStage',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(tracks: PlayerController.demoLibrary);
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await tester.pumpAndSettle();

      await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
      await tester.pumpAndSettle();

      final disc = find.byKey(const Key('mini_player_disc_tap'));
      expect(disc, findsOneWidget);
      expect(
        find.descendant(of: disc, matching: find.byType(ClipPath)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: disc, matching: find.byType(CustomPaint)),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.byKey(const Key('mini_player_disc_progress_ring')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'slow horizontal drag past threshold skips track and snaps pill back',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(tracks: PlayerController.demoLibrary);
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await tester.pumpAndSettle();

      await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
      await tester.pumpAndSettle();

      final miniPlayer = find.byKey(const Key('mini_player'));
      await tester.drag(miniPlayer, const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(controller.currentTrack?.title, 'Paper Light');

      await tester.drag(miniPlayer, const Offset(80, 0));
      await tester.pumpAndSettle();
      expect(controller.currentTrack?.title, 'Night Drive');
    },
  );

  testWidgets(
    'desktop MiniPlayer shares CD spindle disc + progress ring with mobile and shows live lyrics',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const syncedLyrics = LyricsPayload(
        source: 'lrclib',
        lines: [
          LyricLine(start: Duration.zero, text: 'Desktop live lyric line'),
          LyricLine(start: Duration(seconds: 10), text: 'Next chorus'),
        ],
      );
      var lyricsToggled = false;
      final controller = PlayerController(
        tracks: PlayerController.demoLibrary,
        onSearchLyricsOnline: (_, _, _) async => syncedLyrics,
      );
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await controller.searchLyricsOnline('Night Drive');

      await tester.pumpWidget(
        _wrap(
          MiniPlayer(
            controller: controller,
            onToggleLyrics: () => lyricsToggled = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final disc = find.byKey(const Key('mini_player_disc_tap'));
      expect(disc, findsOneWidget);
      expect(
        find.byKey(const Key('mini_player_disc_progress_ring')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('mini_player_live_lyric')), findsOneWidget);
      expect(find.text('Desktop live lyric line'), findsOneWidget);

      final lyricsBtn = find.byKey(const Key('desktop_lyrics_toggle_btn'));
      expect(lyricsBtn, findsOneWidget);
      await tester.tap(lyricsBtn);
      await tester.pump(const Duration(milliseconds: 150));
      expect(lyricsToggled, isTrue);
    },
  );

  testWidgets(
    'mobile MiniPlayer displays live active lyric line when synced lyrics exist',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const syncedLyrics = LyricsPayload(
        source: 'lrclib',
        lines: [
          LyricLine(start: Duration.zero, text: 'Mobile live lyric line'),
        ],
      );
      final controller = PlayerController(
        tracks: PlayerController.demoLibrary,
        onSearchLyricsOnline: (_, _, _) async => syncedLyrics,
      );
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await controller.searchLyricsOnline('Night Drive');

      await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('mini_player_live_lyric')), findsOneWidget);
      expect(find.text('Mobile live lyric line'), findsOneWidget);
    },
  );
}
