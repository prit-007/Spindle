import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/ambient_backdrop.dart';
import 'package:app_ui/src/widgets/cinema_lyric_stage.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  testWidgets(
    'uses WaveformSeekbar instead of Material Slider and toggles shuffle/repeat',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byType(WaveformSeekbar), findsOneWidget);
      expect(find.byKey(const Key('shuffle_button')), findsOneWidget);
      expect(find.byKey(const Key('repeat_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('shuffle_button')));
      await tester.pumpAndSettle();
      expect(controller.shuffleEnabled, isTrue);

      await tester.tap(find.byKey(const Key('repeat_button')));
      await tester.pumpAndSettle();
      expect(controller.repeatMode, RepeatMode.all);
    },
  );

  testWidgets('desktop width shows 3-panel Queue, Stage, and Lyrics console', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('np_toggle_queue')));
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byKey(const Key('desktop_now_playing_queue_panel')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('np_toggle_lyrics')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('cinema_full_lyrics_drawer')), findsOneWidget);
    expect(find.text('Lyrics'), findsOneWidget);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('Afterimage'), findsOneWidget);
  });

  testWidgets(
    'long album and composer metadata does not overflow on compact width',
    (tester) async {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;

        final controller = PlayerController(
          tracks: [
            Track(
              id: 'long-1',
              title: 'Jaan Se Guzarte Hain (Extended Soundtrack Version)',
              artist: 'Shashwat Sachdev & Khan Saab',
              album:
                  'Dhurandhar The Revenge (Original Motion Picture Soundtrack)',
              composer: 'Shashwat Sachdev & Nusrat Fateh Ali Khan',
              genre: 'Bollywood, Indian Classical, Motion Picture Soundtrack',
              format: 'FLAC',
              sampleRate: 48000,
              bitrate: 1764,
              duration: const Duration(minutes: 5, seconds: 32),
            ),
          ],
        );

        await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open_tools_sheet')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Signal'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Dhurandhar The Revenge (Original Motion Picture Soundtrack)',
          ),
          findsWidgets,
        );
        expect(find.byType(AmbientBackdrop), findsNothing);
        await tester.tap(find.byKey(const Key('close_bottom_sheet')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        addTearDown(controller.dispose);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'NowPlayingView provides Start Radio, ReorderableListView queue, and Walkman specs card',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('start_radio_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('start_radio_button')));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('open_queue_sheet')));
      await tester.pumpAndSettle();
      expect(find.byType(ReorderableList), findsOneWidget);

      await tester.tap(find.byKey(const Key('close_bottom_sheet')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_tools_sheet')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Signal'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('walkman_specs_card')), findsOneWidget);
    },
  );

  testWidgets(
    'NowPlayingView toggles remaining time and handles Esc to close',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var closed = false;
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          NowPlayingView(controller: controller, onClose: () => closed = true),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('PLAYING FROM'), findsOneWidget);
      expect(find.byKey(const Key('duration_toggle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('duration_toggle')));
      await tester.pump();
      expect(find.textContaining('−'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(closed, isTrue);
    },
  );

  testWidgets('NowPlayingView shows 4s Undo bar when removing a queue item', (
    tester,
  ) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);
    final initialCount = controller.queue.length;

    await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_queue_sheet')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('queue_item_more_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('remove_queue_0')));
    await tester.pump();
    expect(controller.queue.length, initialCount - 1);
    expect(find.byKey(const Key('queue_undo_bar')), findsOneWidget);

    await tester.ensureVisible(find.text('Undo'));
    await tester.pump();
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.queue.length, initialCount);
    expect(find.byKey(const Key('queue_undo_bar')), findsNothing);
  });

  testWidgets('mobile bottom sheets open and vertical drag dismisses cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var closed = false;
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        NowPlayingView(controller: controller, onClose: () => closed = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_lyrics_sheet')));
    await tester.pumpAndSettle();
    expect(find.byType(LyricsView), findsOneWidget);

    await tester.tap(find.byKey(const Key('close_bottom_sheet')));
    await tester.pumpAndSettle();

    await tester.fling(find.byType(NowPlayingView), const Offset(0, 260), 1200);
    await tester.pumpAndSettle();
    expect(closed, isTrue);
  });

  testWidgets(
    'rotating NowPlayingView between portrait and landscape does not throw ScrollController error',
    (tester) async {
      tester.view.physicalSize = const Size(400, 890);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      // Rotate to landscape (triggers compact -> wide layout switch)
      tester.view.physicalSize = const Size(890, 400);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Rotate back to portrait
      tester.view.physicalSize = const Size(400, 890);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shows inline active lyric preview when synced lyrics exist and tapping opens lyrics, plus connected action bar',
    (tester) async {
      tester.view.physicalSize = const Size(400, 890);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const syncedLyrics = LyricsPayload(
        source: 'lrclib',
        lines: [
          LyricLine(start: Duration.zero, text: 'First glowing line'),
          LyricLine(start: Duration(seconds: 10), text: 'Second chorus line'),
        ],
      );

      final controller = PlayerController(
        onSearchLyricsOnline: (_, _, _) async => syncedLyrics,
      );
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await controller.searchLyricsOnline('Night Drive');

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('np_connected_bar')), findsOneWidget);
      expect(find.byType(CinemaLyricStage), findsOneWidget);

      await tester.tap(find.byKey(const Key('open_lyrics_sheet')));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(LyricsView), findsOneWidget);
    },
  );

  testWidgets(
    'compactLandscape Karaoke mode shows Cinema Lyrical Stage instead of cramped full list',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const syncedLyrics = LyricsPayload(
        source: 'lrclib',
        lines: [
          LyricLine(start: Duration.zero, text: 'Prev line'),
          LyricLine(start: Duration(seconds: 2), text: 'Cinema active line'),
          LyricLine(start: Duration(seconds: 8), text: 'Next ghost line'),
        ],
      );

      final controller = PlayerController(
        onSearchLyricsOnline: (_, _, _) async => syncedLyrics,
      );
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);
      await controller.searchLyricsOnline('Night Drive');
      await controller.seek(const Duration(seconds: 3));

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.byType(CinemaLyricStage), findsOneWidget);
      expect(find.textContaining('Cinema active line'), findsOneWidget);
      expect(find.textContaining('Next ghost line'), findsOneWidget);
    },
  );

  testWidgets(
    'NowPlayingView portrait uses 44dp+ action group below title and desktop shows inline volume slider',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 150));

      final actionSize = tester.getSize(
        find.byKey(const Key('now_playing_action_group')),
      );
      expect(actionSize.height, greaterThanOrEqualTo(44));
      expect(find.byKey(const Key('now_playing_volume_slider')), findsNothing);

      // Desktop layout shows inline volume slider.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 150));

      expect(
        find.byKey(const Key('now_playing_volume_slider')),
        findsOneWidget,
      );
    },
  );
}
